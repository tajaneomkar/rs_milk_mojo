import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/billing/billing.dart';
import '../../../domain/models/farm.dart';
import '../../shell/app_shell.dart';
import '../../widgets/feedback.dart';
import 'bill_text.dart';
import 'file_save_stub.dart' if (dart.library.io) 'file_save_io.dart';
import 'jpeg_encoder_stub.dart'
    if (dart.library.js_interop) 'jpeg_encoder_web.dart';

/// A generated bill PDF plus its page images (for the preview screen).
class BillPdfResult {
  const BillPdfResult({
    required this.bytes,
    required this.pages,
    required this.filename,
  });

  final Uint8List bytes;
  final List<Uint8List> pages;
  final String filename;
}

/// Builds printable monthly bills.
///
/// The `pdf` package cannot shape Marathi/Hindi text (matras and conjuncts
/// come out broken), so each A4 page is drawn by Flutter itself — which
/// shapes Devanagari correctly — into an image, and the images are placed in
/// the PDF, one per page.
class BillPdf {
  BillPdf._();

  static const Size pageSize = Size(595, 842); // A4 in points
  static const double _pixelRatio = 2.5;

  // Fixed layout metrics (points) so pagination is predictable.
  static const double _margin = 30;
  static const double _headerFirst = 206;
  static const double _headerNext = 40;
  static const double _tableHeader = 26;
  static const double _rowHeight = 20;
  static const double _footer = 26;
  static const double _totals = 214;

  /// ASCII-safe file name, e.g. RS_Milk_Mojo_Suresh_Patil_December_2026.pdf
  static String fileName(CustomerBill bill) {
    var name = bill.customer.name
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    if (!RegExp(r'[A-Za-z]').hasMatch(name)) {
      final id = bill.customer.id;
      name = 'Customer_${id.substring(0, math.min(6, id.length))}';
    }
    final month = L10n('en').monthName(bill.month.month);
    return 'RS_Milk_Mojo_${name}_${month}_${bill.month.year}.pdf';
  }

  /// Splits [rowCount] rows into pages; the totals go on the last page.
  static List<_PageSpec> _paginate(int rowCount) {
    final usable = pageSize.height - 2 * _margin;
    final firstCap =
        ((usable - _headerFirst - _tableHeader - _footer) / _rowHeight).floor();
    final nextCap =
        ((usable - _headerNext - _tableHeader - _footer) / _rowHeight).floor();
    final totalsRows = (_totals / _rowHeight).ceil();
    final pages = <_PageSpec>[];
    var start = 0;
    var remaining = rowCount;
    while (true) {
      final first = pages.isEmpty;
      final cap = first ? firstCap : nextCap;
      if (remaining <= cap - totalsRows) {
        pages.add(_PageSpec(start, remaining, first: first, totals: true));
        break;
      }
      if (remaining <= cap) {
        pages.add(_PageSpec(start, remaining, first: first, totals: false));
        pages.add(
          const _PageSpec(0, 0, first: false, totals: true, emptyTable: true),
        );
        break;
      }
      pages.add(_PageSpec(start, cap, first: first, totals: false));
      start += cap;
      remaining -= cap;
    }
    return pages;
  }

  /// Generates the PDF in the language of [l].
  static Future<BillPdfResult> generate({
    required L10n l,
    required Farm farm,
    required CustomerBill bill,
    required List<BillLine> lines,
  }) async {
    ui.Image? logo;
    try {
      logo = await _loadLogo();
      // Let the button's spinner appear before the heavy work starts.
      await _letSpinnerPaint();
      final rows = lines.isEmpty ? 1 : lines.length;
      final specs = _paginate(rows);
      final twice = twoShiftDates(lines);
      final rendered = <_RenderedPage>[];
      for (var i = 0; i < specs.length; i++) {
        final page = _BillPage(
          l: l,
          logo: logo,
          farm: farm,
          bill: bill,
          lines: lines,
          twice: twice,
          spec: specs[i],
          pageNumber: i + 1,
          pageCount: specs.length,
        );
        rendered.add(await _renderPage(page, l.languageCode));
        await _letSpinnerPaint();
      }
      // Compressing the pages is CPU heavy, so it runs in a background
      // isolate (on the web `compute` runs inline).
      final bytes = await compute(_buildDocument, (
        title: fileName(bill),
        author: farm.dairyName,
        pages: rendered,
      ));
      return BillPdfResult(
        bytes: bytes,
        pages: [for (final p in rendered) p.preview],
        filename: fileName(bill),
      );
    } catch (e, s) {
      debugPrint('PDF generation failed: $e\n$s');
      throw AppException('pdf_failed', detail: '$e');
    } finally {
      logo?.dispose();
    }
  }

  /// Decoded up front, because the offscreen page is drawn in a single pass
  /// and cannot wait for an image to load. A bill without a logo is still fine.
  static Future<ui.Image?> _loadLogo() async {
    try {
      final data = await rootBundle.load(BrandMark.asset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetWidth: 160,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (e) {
      debugPrint('Logo not available for PDF: $e');
      return null;
    }
  }

  /// Waits for the current frame, and on the web also gives the browser time
  /// to actually draw it before more work starts.
  static Future<void> _letSpinnerPaint() async {
    await WidgetsBinding.instance.endOfFrame;
    if (kIsWeb) await Future<void>.delayed(const Duration(milliseconds: 60));
  }

  /// Puts the rendered pages into a PDF. The raw pixels are embedded
  /// directly; going through the PNG would mean decoding it again in Dart.
  static Future<Uint8List> _buildDocument(
    ({String title, String author, List<_RenderedPage> pages}) args,
  ) {
    final doc = pw.Document(
      title: args.title,
      author: args.author,
      creator: 'RS Milk Mojo',
    );
    for (final page in args.pages) {
      final rgba = page.rgba;
      final pw.ImageProvider image;
      if (rgba == null) {
        // Already a JPEG, which a PDF can contain as it is.
        image = pw.MemoryImage(page.preview);
      } else {
        final rgb = Uint8List(page.width * page.height * 3);
        for (var o = 0, i = 0; o < rgb.length; o += 3, i += 4) {
          rgb[o] = rgba[i];
          rgb[o + 1] = rgba[i + 1];
          rgb[o + 2] = rgba[i + 2];
        }
        image = pw.ImageProxy(
          PdfImage(
            doc.document,
            image: rgb,
            width: page.width,
            height: page.height,
            alpha: false,
          ),
        );
      }
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(image, fit: pw.BoxFit.fill),
        ),
      );
    }
    return doc.save();
  }

  /// Draws [page] offscreen.
  static Future<_RenderedPage> _renderPage(Widget page, String lang) async {
    final devanagari = lang == 'mr' || lang == 'hi';
    final boundary = RenderRepaintBoundary();
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final renderView = RenderView(
      view: view,
      child: RenderPositionedBox(alignment: Alignment.center, child: boundary),
      configuration: ViewConfiguration(
        logicalConstraints: BoxConstraints.tight(pageSize),
        physicalConstraints: BoxConstraints.tight(pageSize * _pixelRatio),
        devicePixelRatio: _pixelRatio,
      ),
    );
    final pipelineOwner = PipelineOwner()..rootNode = renderView;
    renderView.prepareInitialFrame();
    final focusManager = FocusManager();
    final buildOwner = BuildOwner(focusManager: focusManager);
    final root = RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: MediaQuery(
        data: const MediaQueryData(
          size: pageSize,
          textScaler: TextScaler.noScaling,
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: DefaultTextStyle(
            style: TextStyle(
              fontFamily: devanagari ? 'NotoSansDevanagari' : 'Poppins',
              fontFamilyFallback: devanagari
                  ? const ['Poppins']
                  : const ['NotoSansDevanagari'],
              color: AppColors.pdfText,
              fontSize: 10.5,
            ),
            child: page,
          ),
        ),
      ),
    ).attachToRenderTree(buildOwner);
    try {
      buildOwner.buildScope(root);
      buildOwner.finalizeTree();
      pipelineOwner
        ..flushLayout()
        ..flushCompositingBits()
        ..flushPaint();
      final ui.Image image = await boundary.toImage(pixelRatio: _pixelRatio);
      try {
        final data = await image.toByteData();
        if (data == null) throw StateError('Could not read page');
        final rgba = data.buffer.asUint8List();
        final jpeg = await encodeJpeg(rgba, image.width, image.height);
        if (jpeg != null) {
          return (
            preview: jpeg,
            rgba: null,
            width: image.width,
            height: image.height,
          );
        }
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        if (png == null) throw StateError('Could not encode page');
        return (
          preview: png.buffer.asUint8List(),
          rgba: rgba,
          width: image.width,
          height: image.height,
        );
      } finally {
        image.dispose();
      }
    } finally {
      focusManager.dispose();
    }
  }

  // ------------------------------------------------------------- actions

  static bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Saves the PDF. Shows "PDF downloaded successfully." only when a file was
  /// actually saved (or, on the web, the browser download was started).
  /// Returns true if the PDF was saved.
  static Future<bool> download(BuildContext context, BillPdfResult pdf) async {
    final l = context.l10n;
    if (kIsWeb) {
      final ok = await Printing.sharePdf(
        bytes: pdf.bytes,
        filename: pdf.filename,
      );
      if (ok && context.mounted) showSuccess(context, l.t('pdf_downloaded'));
      return ok;
    }
    String? saved;
    if (_isMobile) {
      saved = await FilePicker.platform.saveFile(
        dialogTitle: l.t('pdf_download'),
        fileName: pdf.filename,
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        bytes: pdf.bytes,
      );
    } else {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: l.t('pdf_download'),
        fileName: pdf.filename,
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (path != null) {
        final fixed = path.toLowerCase().endsWith('.pdf') ? path : '$path.pdf';
        await writeBytesToPath(fixed, pdf.bytes);
        saved = fixed;
      }
    }
    if (saved != null && context.mounted) {
      showSuccess(context, l.t('pdf_downloaded'));
    }
    return saved != null;
  }

  static Future<void> share(BuildContext context, BillPdfResult pdf) async {
    final l = context.l10n;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    final result = await Share.shareXFiles(
      [
        XFile.fromData(
          pdf.bytes,
          name: pdf.filename,
          mimeType: 'application/pdf',
        ),
      ],
      fileNameOverrides: [pdf.filename],
      sharePositionOrigin: origin,
    );
    if (!context.mounted) return;
    if (result.status == ShareResultStatus.success) {
      showSuccess(context, l.t('pdf_shared'));
    } else if (result.status == ShareResultStatus.unavailable) {
      showInfo(context, l.t('pdf_ready_share'));
    }
  }
}

typedef _RenderedPage = ({
  Uint8List preview,
  Uint8List? rgba,
  int width,
  int height,
});

class _PageSpec {
  const _PageSpec(
    this.start,
    this.count, {
    required this.first,
    required this.totals,
    this.emptyTable = false,
  });

  final int start;
  final int count;
  final bool first;
  final bool totals;

  /// Page that only carries the totals (no table).
  final bool emptyTable;
}

class _BillPage extends StatelessWidget {
  const _BillPage({
    required this.l,
    required this.logo,
    required this.farm,
    required this.bill,
    required this.lines,
    required this.twice,
    required this.spec,
    required this.pageNumber,
    required this.pageCount,
  });

  final L10n l;
  final ui.Image? logo;
  final Farm farm;
  final CustomerBill bill;
  final List<BillLine> lines;
  final Set<String> twice;
  final _PageSpec spec;
  final int pageNumber;
  final int pageCount;

  Widget _text(
    String s, {
    double size = 10.5,
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.pdfText,
    TextAlign align = TextAlign.start,
  }) => Text(
    s,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
    style: TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.25,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: BillPdf.pageSize.width,
      height: BillPdf.pageSize.height,
      color: AppColors.pdfPaper,
      padding: const EdgeInsets.all(BillPdf._margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: spec.first ? BillPdf._headerFirst : BillPdf._headerNext,
            child: spec.first ? _firstHeader() : _nextHeader(),
          ),
          if (!spec.emptyTable) ...[
            _tableHeaderRow(),
            for (var i = 0; i < spec.count; i++) _row(spec.start + i),
          ],
          if (spec.totals) ...[
            const SizedBox(height: 12),
            SizedBox(height: BillPdf._totals - 12, child: _totalsBlock()),
          ],
          const Spacer(),
          SizedBox(
            height: BillPdf._footer,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _text(
                    l.t('pdf_footer'),
                    size: 8.5,
                    color: AppColors.pdfMuted,
                  ),
                ),
                _text(
                  l.t('pdf_page', {'n': pageNumber, 'total': pageCount}),
                  size: 8.5,
                  color: AppColors.pdfMuted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _firstHeader() {
    final c = bill.customer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.pdfAccent,
            borderRadius: BorderRadius.circular(10),
            border: const Border(
              left: BorderSide(color: AppColors.pdfAccentStrong, width: 6),
            ),
          ),
          child: Row(
            children: [
              if (logo != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: RawImage(
                    image: logo,
                    width: 46,
                    height: 46,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _text('RS Milk Mojo', size: 17, weight: FontWeight.w700),
                    _text(
                      l.t('pdf_title'),
                      size: 11,
                      color: AppColors.pdfMuted,
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _text(
                    l.monthYear(bill.month),
                    size: 14,
                    weight: FontWeight.w700,
                  ),
                  _text(l.t('bill_month'), size: 9, color: AppColors.pdfMuted),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 96,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _infoBox(l.t('bill_dairy'), [
                  farm.dairyName,
                  if (farm.farmerName.trim().isNotEmpty)
                    '${l.t('bill_farmer')}: ${farm.farmerName}',
                  if (farm.phone.trim().isNotEmpty)
                    '${l.t('pdf_mobile')}: ${farm.phone}',
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _infoBox(l.t('bill_customer'), [
                  c.name,
                  if (c.phone.trim().isNotEmpty)
                    '${l.t('pdf_mobile')}: ${c.phone}',
                  if (c.address.trim().isNotEmpty) c.address,
                ]),
              ),
            ],
          ),
        ),
        const Spacer(),
        _text(l.t('bill_daily'), size: 12, weight: FontWeight.w600),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _infoBox(String title, List<String> lines) => Container(
    height: 96,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.pdfLine),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _text(title, size: 9, color: AppColors.pdfMuted),
        const SizedBox(height: 2),
        if (lines.isNotEmpty)
          _text(lines.first, size: 12.5, weight: FontWeight.w600),
        for (final s in lines.skip(1).take(3)) _text(s, size: 9.5),
      ],
    ),
  );

  Widget _nextHeader() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: _text(
          '${bill.customer.name} · ${l.monthYear(bill.month)}',
          size: 11,
          weight: FontWeight.w600,
        ),
      ),
      _text(
        'RS Milk Mojo (${l.t('pdf_continued')})',
        size: 9,
        color: AppColors.pdfMuted,
      ),
    ],
  );

  Widget _tableHeaderRow() => Container(
    height: BillPdf._tableHeader,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: const BoxDecoration(
      color: AppColors.pdfTableHeader,
      borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
    ),
    child: Row(
      children: [
        Expanded(
          flex: 4,
          child: _text(l.t('bill_col_date'), weight: FontWeight.w600),
        ),
        Expanded(
          flex: 2,
          child: _text(
            l.t('bill_col_qty'),
            weight: FontWeight.w600,
            align: TextAlign.end,
          ),
        ),
        Expanded(
          flex: 3,
          child: _text(
            l.t('bill_col_rate'),
            weight: FontWeight.w600,
            align: TextAlign.end,
          ),
        ),
        Expanded(
          flex: 3,
          child: _text(
            l.t('bill_col_amount'),
            weight: FontWeight.w600,
            align: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  Widget _row(int index) {
    final shaded = index.isOdd;
    final decoration = BoxDecoration(
      color: shaded ? AppColors.pdfRowShade : AppColors.pdfPaper,
      border: const Border(
        left: BorderSide(color: AppColors.pdfLine),
        right: BorderSide(color: AppColors.pdfLine),
        bottom: BorderSide(color: AppColors.pdfLine, width: 0.6),
      ),
    );
    if (lines.isEmpty) {
      return Container(
        height: BillPdf._rowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: decoration,
        alignment: Alignment.centerLeft,
        child: _text(l.t('bill_no_milk'), color: AppColors.pdfMuted),
      );
    }
    final line = lines[index];
    final shift = twice.contains(line.dateKey)
        ? ' (${l.t(line.shift.l10nKey)})'
        : '';
    return Container(
      height: BillPdf._rowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: decoration,
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: _text('${l.date(Dates.parse(line.dateKey))}$shift'),
          ),
          Expanded(
            flex: 2,
            child: _text(qtyText(l, line.ml), align: TextAlign.end),
          ),
          Expanded(
            flex: 3,
            child: _text(
              '${Money.format(line.ratePaise)}${l.t('per_litre')}',
              align: TextAlign.end,
            ),
          ),
          Expanded(
            flex: 3,
            child: _text(Money.format(line.amountPaise), align: TextAlign.end),
          ),
        ],
      ),
    );
  }

  Widget _totalsBlock() {
    final previousAdvance = bill.previousPaise < 0;
    final advance = bill.remainingPaise < 0;
    Widget row(String label, String value, {bool strong = false}) => SizedBox(
      height: 21,
      child: Row(
        children: [
          Expanded(
            child: _text(
              label,
              size: strong ? 12 : 10.5,
              weight: strong ? FontWeight.w700 : FontWeight.w400,
              color: strong ? AppColors.pdfText : AppColors.pdfMuted,
            ),
          ),
          _text(
            value,
            size: strong ? 12.5 : 10.5,
            weight: strong ? FontWeight.w700 : FontWeight.w600,
          ),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Spacer(),
        Container(
          width: 300,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.pdfLine),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row(l.t('bill_total_milk'), qtyText(l, bill.milkMl)),
              row(l.t('bill_milk_amount'), Money.format(bill.milkPaise)),
              row(
                l.t(
                  previousAdvance ? 'bill_previous_advance' : 'bill_previous',
                ),
                Money.format(bill.previousPaise.abs()),
              ),
              const Divider(height: 8, color: AppColors.pdfLine),
              row(
                l.t('bill_payable'),
                Money.format(bill.payablePaise),
                strong: true,
              ),
              row(l.t('bill_paid'), Money.format(bill.paidPaise)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: AppColors.pdfAccent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: row(
                  l.t(advance ? 'wa_advance' : 'bill_remaining'),
                  Money.format(
                    advance ? bill.advancePaise : bill.remainingPaise,
                  ),
                  strong: true,
                ),
              ),
              const SizedBox(height: 4),
              row(l.t('pdf_status'), l.t(bill.status.l10nKey)),
            ],
          ),
        ),
      ],
    );
  }
}
