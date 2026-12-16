import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import '../../widgets/async_button.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import 'bill_text.dart';
import 'file_save_stub.dart' if (dart.library.io) 'file_save_io.dart';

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
    try {
      // Make sure fonts are ready before drawing offscreen.
      await Future<void>.delayed(Duration.zero);
      final rows = lines.isEmpty ? 1 : lines.length;
      final specs = _paginate(rows);
      final twice = twoShiftDates(lines);
      final pngs = <Uint8List>[];
      for (var i = 0; i < specs.length; i++) {
        final page = _BillPage(
          l: l,
          farm: farm,
          bill: bill,
          lines: lines,
          twice: twice,
          spec: specs[i],
          pageNumber: i + 1,
          pageCount: specs.length,
        );
        pngs.add(await _renderPng(page, l.languageCode));
      }
      final doc = pw.Document(
        title: fileName(bill),
        author: farm.dairyName,
        creator: 'RS Milk Mojo',
      );
      for (final png in pngs) {
        final image = pw.MemoryImage(png);
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Image(image, fit: pw.BoxFit.fill),
          ),
        );
      }
      final bytes = await doc.save();
      return BillPdfResult(bytes: bytes, pages: pngs, filename: fileName(bill));
    } catch (e, s) {
      debugPrint('PDF generation failed: $e\n$s');
      throw AppException('pdf_failed', detail: '$e');
    }
  }

  /// Draws [page] offscreen and returns it as PNG bytes.
  static Future<Uint8List> _renderPng(Widget page, String lang) async {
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
              color: AppColors.textPrimary,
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
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('Could not encode page');
      return data.buffer.asUint8List();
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
  static Future<void> download(BuildContext context, BillPdfResult pdf) async {
    final l = context.l10n;
    if (kIsWeb) {
      final ok = await Printing.sharePdf(
        bytes: pdf.bytes,
        filename: pdf.filename,
      );
      if (ok && context.mounted) showSuccess(context, l.t('pdf_downloaded'));
      return;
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

  static Future<void> printPdf(BuildContext context, BillPdfResult pdf) async {
    try {
      await Printing.layoutPdf(
        onLayout: (_) async => pdf.bytes,
        name: pdf.filename,
      );
    } catch (e) {
      throw AppException('pdf_print_failed', detail: '$e');
    }
  }
}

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

// Print-friendly colours.
const _peach = Color(0xFFFCE3CF);
const _peachStrong = Color(0xFFF4AD78);
const _blue = Color(0xFFE5EDF7);
const _line = Color(0xFFE8DDD4);
const _muted = Color(0xFF716B66);

class _BillPage extends StatelessWidget {
  const _BillPage({
    required this.l,
    required this.farm,
    required this.bill,
    required this.lines,
    required this.twice,
    required this.spec,
    required this.pageNumber,
    required this.pageCount,
  });

  final L10n l;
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
    Color color = AppColors.textPrimary,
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
      color: Colors.white,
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
                  child: _text(l.t('pdf_footer'), size: 8.5, color: _muted),
                ),
                _text(
                  l.t('pdf_page', {'n': pageNumber, 'total': pageCount}),
                  size: 8.5,
                  color: _muted,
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
            color: _peach,
            borderRadius: BorderRadius.circular(10),
            border: const Border(
              left: BorderSide(color: _peachStrong, width: 6),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _text('RS Milk Mojo', size: 17, weight: FontWeight.w700),
                    _text(l.t('pdf_title'), size: 11, color: _muted),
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
                  _text(l.t('bill_month'), size: 9, color: _muted),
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
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _text(title, size: 9, color: _muted),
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
      _text('RS Milk Mojo (${l.t('pdf_continued')})', size: 9, color: _muted),
    ],
  );

  Widget _tableHeaderRow() => Container(
    height: BillPdf._tableHeader,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: const BoxDecoration(
      color: _blue,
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
      color: shaded ? const Color(0xFFFFFBF7) : Colors.white,
      border: const Border(
        left: BorderSide(color: _line),
        right: BorderSide(color: _line),
        bottom: BorderSide(color: _line, width: 0.6),
      ),
    );
    if (lines.isEmpty) {
      return Container(
        height: BillPdf._rowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: decoration,
        alignment: Alignment.centerLeft,
        child: _text(l.t('bill_no_milk'), color: _muted),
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
              color: strong ? AppColors.textPrimary : _muted,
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
            border: Border.all(color: _line),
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
              const Divider(height: 8, color: _line),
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
                  color: _peach,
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

/// Shows the generated pages with Share / Download / Print buttons.
class BillPdfPreviewScreen extends StatelessWidget {
  const BillPdfPreviewScreen({super.key, required this.pdf});

  final BillPdfResult pdf;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.t('pdf_preview'))),
      body: ListView.separated(
        padding: pagePadding(context),
        itemCount: pdf.pages.length,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (_, i) => PageBody(
          maxWidth: 720,
          child: AspectRatio(
            aspectRatio: BillPdf.pageSize.width / BillPdf.pageSize.height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: InteractiveViewer(
                maxScale: 4,
                child: Image.memory(
                  pdf.pages[i],
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.card,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Builder(
                  builder: (ctx) => AsyncButton(
                    label: l.t('pdf_share'),
                    icon: Icons.share_rounded,
                    expand: true,
                    onPressed: () => BillPdf.share(ctx, pdf),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AsyncButton(
                  label: l.t('pdf_download'),
                  icon: Icons.download_rounded,
                  style: AsyncButtonStyle.outlined,
                  expand: true,
                  onPressed: () => BillPdf.download(context, pdf),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: l.t('pdf_print'),
                onPressed: () async {
                  try {
                    await BillPdf.printPdf(context, pdf);
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                },
                icon: const Icon(Icons.print_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
