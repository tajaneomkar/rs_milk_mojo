import 'package:flutter_test/flutter_test.dart';
import 'package:rs_milk_mojo/core/errors/exceptions.dart';
import 'package:rs_milk_mojo/core/utils/dairy_math.dart';
import 'package:rs_milk_mojo/data/repositories/local_auth_repository.dart';
import 'package:rs_milk_mojo/data/repositories/local_dairy_repository.dart';
import 'package:rs_milk_mojo/domain/models/cow.dart';
import 'package:rs_milk_mojo/domain/models/customer.dart';
import 'package:rs_milk_mojo/domain/models/customer_delivery.dart';
import 'package:rs_milk_mojo/domain/models/enums.dart';
import 'package:rs_milk_mojo/domain/models/farm.dart';
import 'package:rs_milk_mojo/domain/models/user_account.dart';
import 'package:rs_milk_mojo/domain/services/billing_engine.dart';
import 'package:rs_milk_mojo/domain/services/demo_data_seed.dart';
import 'package:rs_milk_mojo/domain/services/pdf_export_service.dart';
import 'package:rs_milk_mojo/domain/services/whatsapp_bill_formatter.dart';

void main() {
  group('DairyMath integer precision & rounding', () {
    test('rounds line charges half-up to nearest paisa', () {
      expect(
        DairyMath.lineChargePaise(millilitres: 1000, ratePerLitrePaise: 6500),
        6500,
      );
      expect(
        DairyMath.lineChargePaise(millilitres: 500, ratePerLitrePaise: 6501),
        3251, // 3250.5 -> 3251
      );
      expect(
        DairyMath.lineChargePaise(millilitres: 250, ratePerLitrePaise: 6501),
        1625, // 1625.25 -> 1625
      );
      expect(DairyMath.parseRupeesToPaise('65.50'), 6550);
      expect(DairyMath.parseLitresToMl('1.75'), 1750);
    });
  });

  group('Workflows 1–9: End-to-End Dairy Ledger Verification', () {
    late LocalAuthRepository auth;
    late LocalDairyRepository repo;

    setUp(() {
      auth = LocalAuthRepository();
      repo = LocalDairyRepository();
    });

    test('1. New owner signs up, creates a farm, and adds a customer', () async {
      final user = await auth.signUp(
        email: 'suresh@farm.in',
        password: 'password123',
        displayName: 'Suresh',
      );
      expect(user.emailVerified, isFalse);
      await auth.sendEmailVerification();
      final verified = await auth.reloadUser();
      expect(verified!.emailVerified, isTrue);

      final farm = await repo.createFarm(
        ownerUid: user.uid,
        ownerEmail: user.email,
        name: 'Krishna Dairy',
        ownerName: 'Suresh Patil',
        phoneNumber: '9876543210',
        address: 'Pune',
        defaultPricePerLitrePaise: 6500,
        preferredDueDay: 5,
        languageCode: 'en',
        timeZone: 'Asia/Kolkata',
      );

      final customer = await repo.saveCustomer(
        customer: Customer(
          id: 'cust_1',
          farmId: farm.id,
          name: 'Kulkarni Household',
          phone: '9822001122',
          whatsappNumber: '9822001122',
          defaultMorningMl: 2000,
          defaultEveningMl: 1000,
          pricePerLitrePaise: 6500,
          createdAt: DateTime(2026, 1, 1),
        ),
        actorUid: user.uid,
      );

      final customers = await repo.getCustomers(farm.id, user.uid);
      expect(customers.length, 1);
      expect(customers.first.id, customer.id);
    });

    test('2. Farmer records one shift for 12+ cows and confirms daily deliveries',
        () async {
      final user = await auth.signUp(
        email: 'owner2@farm.in',
        password: 'password123',
        displayName: 'Owner',
      );
      final farm = await repo.createFarm(
        ownerUid: user.uid,
        ownerEmail: user.email,
        name: 'Narmada Dairy',
        ownerName: 'Owner',
        phoneNumber: '9876500000',
        address: '',
        defaultPricePerLitrePaise: 6500,
        preferredDueDay: 5,
        languageCode: 'en',
        timeZone: 'Asia/Kolkata',
      );

      final cows = <Cow>[];
      for (var i = 1; i <= 12; i++) {
        final cow = await repo.saveCow(
          cow: Cow(
            id: 'cow_$i',
            farmId: farm.id,
            earTag: 'TAG-${100 + i}',
            name: 'Cow $i',
            createdAt: DateTime(2026, 1, 1),
          ),
          actorUid: user.uid,
        );
        cows.add(cow);
      }

      final dateKey = '2026-03-10';
      await repo.saveProductionBatch(
        farmId: farm.id,
        entries: cows
            .map((c) => MilkProductionEntry(
                  id: MilkProductionEntry.makeId(
                      c.id, dateKey, MilkShift.morning),
                  farmId: farm.id,
                  cowId: c.id,
                  dateKey: dateKey,
                  shift: MilkShift.morning,
                  quantityMl: 8000,
                  recordedByUid: user.uid,
                  updatedAt: DateTime(2026, 3, 10, 7),
                ))
            .toList(),
        actorUid: user.uid,
      );

      final prods = await repo.getProductions(farm.id, user.uid);
      expect(prods.length, 12);
      expect(prods.fold<int>(0, (s, p) => s + p.quantityMl), 96000);

      final c1 = await repo.saveCustomer(
        customer: Customer(
          id: 'c1',
          farmId: farm.id,
          name: 'Customer A',
          defaultMorningMl: 2000,
          defaultEveningMl: 0,
          pricePerLitrePaise: 6500,
          createdAt: DateTime(2026, 1, 1),
        ),
        actorUid: user.uid,
      );

      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: CustomerDelivery.makeId(c1.id, dateKey, MilkShift.morning),
            farmId: farm.id,
            customerId: c1.id,
            dateKey: dateKey,
            shift: MilkShift.morning,
            expectedMl: 2000,
            quantityMl: 2000,
            ratePerLitrePaise: c1.pricePerLitrePaise,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 3, 10, 8),
          ),
        ],
        actorUid: user.uid,
      );

      final deliveries = await repo.getDeliveries(farm.id, user.uid);
      expect(deliveries.length, 1);
      expect(deliveries.first.status, DeliveryStatus.delivered);
      expect(deliveries.first.lineChargePaise, 13000); // 2L * Rs 65 = Rs 130
    });

    test('3. Changing default price preserves the price on earlier deliveries',
        () async {
      final user = await auth.signUp(
        email: 'owner3@farm.in',
        password: 'password123',
        displayName: 'Owner',
      );
      final farm = await repo.createFarm(
        ownerUid: user.uid,
        ownerEmail: user.email,
        name: 'Price Safe Farm',
        ownerName: 'Owner',
        phoneNumber: '9876500001',
        address: '',
        defaultPricePerLitrePaise: 6000,
        preferredDueDay: 5,
        languageCode: 'en',
        timeZone: 'Asia/Kolkata',
      );

      final cust = await repo.saveCustomer(
        customer: Customer(
          id: 'c1',
          farmId: farm.id,
          name: 'Customer Price',
          defaultMorningMl: 2000,
          defaultEveningMl: 0,
          pricePerLitrePaise: 6000,
          createdAt: DateTime(2026, 1, 1),
        ),
        actorUid: user.uid,
      );

      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: CustomerDelivery.makeId(cust.id, '2026-01-10', MilkShift.morning),
            farmId: farm.id,
            customerId: cust.id,
            dateKey: '2026-01-10',
            shift: MilkShift.morning,
            expectedMl: 2000,
            quantityMl: 2000,
            ratePerLitrePaise: cust.pricePerLitrePaise,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 1, 10),
          ),
        ],
        actorUid: user.uid,
      );

      // Update farm default price & customer price to Rs 70/L
      await repo.updateFarm(
        farm: farm.copyWith(defaultPricePerLitrePaise: 7000),
        actorUid: user.uid,
      );
      final updatedCust = await repo.saveCustomer(
        customer: cust.copyWith(pricePerLitrePaise: 7000),
        actorUid: user.uid,
      );

      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: CustomerDelivery.makeId(cust.id, '2026-01-20', MilkShift.morning),
            farmId: farm.id,
            customerId: cust.id,
            dateKey: '2026-01-20',
            shift: MilkShift.morning,
            expectedMl: 2000,
            quantityMl: 2000,
            ratePerLitrePaise: updatedCust.pricePerLitrePaise,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 1, 20),
          ),
        ],
        actorUid: user.uid,
      );

      final inv = await repo.finalizeInvoice(
        farmId: farm.id,
        customerId: cust.id,
        year: 2026,
        month: 1,
        actorUid: user.uid,
      );

      // Day 10: 2L * 60 = 120; Day 20: 2L * 70 = 140 => Total = Rs 260 (26000 paise)
      expect(inv.newMilkChargesPaise, 26000);
      expect(inv.lineItems.first.ratePerLitrePaise, 6000);
      expect(inv.lineItems.last.ratePerLitrePaise, 7000);
    });

    test('4. Customer profile shows 12 months of history and filters to one month',
        () {
      final seed = DemoDataSeed.build(
        ownerUid: 'demo_owner',
        ownerEmail: 'demo@farm.in',
        referenceNow: DateTime(2026, 12, 8),
      );
      final cust = seed.customers.first;
      final custInvoices =
          seed.invoices.where((i) => i.customerId == cust.id).toList();
      expect(custInvoices.length, 12);

      // Filter to one month (e.g., Nov 2026)
      final novDeliveries = seed.deliveries
          .where((d) => d.customerId == cust.id && d.periodKey == '2026-11')
          .toList();
      expect(novDeliveries.length, 60); // 30 days * 2 shifts
    });

    test('5. Finalizing the same billing period twice creates one active invoice',
        () async {
      final user = await auth.signUp(
        email: 'owner5@farm.in',
        password: 'password123',
        displayName: 'Owner',
      );
      final farm = await repo.createFarm(
        ownerUid: user.uid,
        ownerEmail: user.email,
        name: 'Idempotent Farm',
        ownerName: 'Owner',
        phoneNumber: '9876500005',
        address: '',
        defaultPricePerLitrePaise: 6500,
        preferredDueDay: 5,
        languageCode: 'en',
        timeZone: 'Asia/Kolkata',
      );
      final cust = await repo.saveCustomer(
        customer: Customer(
          id: 'c1',
          farmId: farm.id,
          name: 'Cust',
          defaultMorningMl: 1000,
          defaultEveningMl: 0,
          pricePerLitrePaise: 6500,
          createdAt: DateTime(2026, 1, 1),
        ),
        actorUid: user.uid,
      );
      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: CustomerDelivery.makeId(cust.id, '2026-01-05', MilkShift.morning),
            farmId: farm.id,
            customerId: cust.id,
            dateKey: '2026-01-05',
            shift: MilkShift.morning,
            expectedMl: 1000,
            quantityMl: 1000,
            ratePerLitrePaise: 6500,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 1, 5),
          ),
        ],
        actorUid: user.uid,
      );

      final first = await repo.finalizeInvoice(
        farmId: farm.id,
        customerId: cust.id,
        year: 2026,
        month: 1,
        actorUid: user.uid,
      );
      final second = await repo.finalizeInvoice(
        farmId: farm.id,
        customerId: cust.id,
        year: 2026,
        month: 1,
        actorUid: user.uid,
      );

      expect(first.id, second.id);
      expect(first.invoiceNumber, second.invoiceNumber);
      final allInvoices = await repo.getInvoices(farm.id, user.uid);
      expect(allInvoices.length, 1);
    });

    test(
        '6. Partial payment carry-forward acceptance scenario (Jan ₹1500, pay ₹500, Feb ₹1800, pay ₹1000 Jan -> live ₹1800, Mar carries ₹1800 once)',
        () async {
      final user = await auth.signUp(
        email: 'owner6@farm.in',
        password: 'password123',
        displayName: 'Owner',
      );
      final farm = await repo.createFarm(
        ownerUid: user.uid,
        ownerEmail: user.email,
        name: 'Carry Forward Dairy',
        ownerName: 'Owner',
        phoneNumber: '9876500006',
        address: '',
        defaultPricePerLitrePaise: 5000,
        preferredDueDay: 5,
        languageCode: 'en',
        timeZone: 'Asia/Kolkata',
      );
      final cust = await repo.saveCustomer(
        customer: Customer(
          id: 'c1',
          farmId: farm.id,
          name: 'Sharma',
          whatsappNumber: '9822100001',
          defaultMorningMl: 1000,
          defaultEveningMl: 0,
          pricePerLitrePaise: 5000, // Rs 50/L
          createdAt: DateTime(2026, 1, 1),
        ),
        actorUid: user.uid,
      );

      // Jan: 30L @ Rs 50/L = Rs 1,500
      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: CustomerDelivery.makeId(cust.id, '2026-01-10', MilkShift.morning),
            farmId: farm.id,
            customerId: cust.id,
            dateKey: '2026-01-10',
            shift: MilkShift.morning,
            expectedMl: 30000,
            quantityMl: 30000,
            ratePerLitrePaise: 5000,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 1, 10),
          ),
        ],
        actorUid: user.uid,
      );
      final janInv = await repo.finalizeInvoice(
        farmId: farm.id,
        customerId: cust.id,
        year: 2026,
        month: 1,
        actorUid: user.uid,
      );
      expect(janInv.newMilkChargesPaise, 150000);

      // Customer pays Rs 500
      await repo.recordPayment(
        farmId: farm.id,
        customerId: cust.id,
        amountPaise: 50000,
        paymentDate: DateTime(2026, 2, 2),
        method: PaymentMethod.cash,
        reference: 'CASH-1',
        notes: 'Partial',
        targetInvoiceId: janInv.id,
        idempotencyKey: 'pay-500',
        actorUid: user.uid,
      );

      // Feb: 36L @ Rs 50/L = Rs 1,800
      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: CustomerDelivery.makeId(cust.id, '2026-02-10', MilkShift.morning),
            farmId: farm.id,
            customerId: cust.id,
            dateKey: '2026-02-10',
            shift: MilkShift.morning,
            expectedMl: 36000,
            quantityMl: 36000,
            ratePerLitrePaise: 5000,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 2, 10),
          ),
        ],
        actorUid: user.uid,
      );
      final febInv = await repo.finalizeInvoice(
        farmId: farm.id,
        customerId: cust.id,
        year: 2026,
        month: 2,
        actorUid: user.uid,
      );

      // Feb snapshot shows Rs 1,000 previous balance and Rs 2,800 total due
      expect(febInv.previousBalanceSnapshotPaise, 100000);
      expect(febInv.newMilkChargesPaise, 180000);
      expect(febInv.snapshotTotalDuePaise, 280000);

      // Customer pays Rs 1,000 against January invoice
      await repo.recordPayment(
        farmId: farm.id,
        customerId: cust.id,
        amountPaise: 100000,
        paymentDate: DateTime(2026, 3, 1),
        method: PaymentMethod.upi,
        reference: 'UPI-1000',
        notes: 'Clear Jan',
        targetInvoiceId: janInv.id,
        idempotencyKey: 'pay-1000',
        actorUid: user.uid,
      );

      final invoicesAfter = await repo.getInvoices(farm.id, user.uid);
      final janUpdated = invoicesAfter.firstWhere((i) => i.id == janInv.id);
      final febUpdated = invoicesAfter.firstWhere((i) => i.id == febInv.id);
      expect(janUpdated.status, InvoiceStatus.paid);
      expect(janUpdated.remainingPaise, 0);

      final liveFeb = BillingEngine.computeLiveSummary(
        invoice: febUpdated,
        customer: cust,
        allCustomerInvoices: invoicesAfter,
        allCustomerAdjustments: const [],
      );
      // Live account balance becomes Rs 1,800; original Feb PDF snapshot still preserves Rs 2,800
      expect(liveFeb.earlierUnpaidTotalPaise, 0);
      expect(liveFeb.amountPayablePaise, 180000);
      expect(febUpdated.snapshotTotalDuePaise, 280000);

      // March carries forward remaining February balance (Rs 1,800) exactly once
      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: CustomerDelivery.makeId(cust.id, '2026-03-10', MilkShift.morning),
            farmId: farm.id,
            customerId: cust.id,
            dateKey: '2026-03-10',
            shift: MilkShift.morning,
            expectedMl: 20000,
            quantityMl: 20000,
            ratePerLitrePaise: 5000,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 3, 10),
          ),
        ],
        actorUid: user.uid,
      );
      final marInv = await repo.finalizeInvoice(
        farmId: farm.id,
        customerId: cust.id,
        year: 2026,
        month: 3,
        actorUid: user.uid,
      );
      expect(marInv.previousBalanceSnapshotPaise, 180000);
      expect(marInv.newMilkChargesPaise, 100000);
      expect(marInv.snapshotTotalDuePaise, 280000);

      // Verify WhatsApp detailed bill text for Feb & Mar
      final waMsg = WhatsAppBillFormatter.buildDetailedBillMessage(
        farm: farm,
        customer: cust,
        invoice: marInv,
        liveSummary: BillingEngine.computeLiveSummary(
          invoice: marInv,
          customer: cust,
          allCustomerInvoices: await repo.getInvoices(farm.id, user.uid),
          allCustomerAdjustments: const [],
        ),
        monthDeliveries: await repo.getDeliveries(farm.id, user.uid),
      );
      expect(waMsg.contains('01 Mar: No delivery.'), isTrue);
      expect(waMsg.contains('10 Mar: AM 20 L @ ₹50/L = ₹1,000'), isTrue);
      expect(waMsg.contains(febUpdated.invoiceNumber), isTrue);
      expect(waMsg.contains('*Amount Payable: ₹2,800*'), isTrue);

      // Verify itemized PDF builds cleanly with non-empty bytes
      final pdfBytes = await PdfExportService.generateInvoicePdf(
        farm: farm,
        customer: cust,
        invoice: marInv,
        liveSummary: BillingEngine.computeLiveSummary(
          invoice: marInv,
          customer: cust,
          allCustomerInvoices: await repo.getInvoices(farm.id, user.uid),
          allCustomerAdjustments: const [],
        ),
        monthDeliveries: await repo.getDeliveries(farm.id, user.uid),
      );
      expect(pdfBytes.length, greaterThan(500));
    });

    test(
        '7. Mark as paid, idempotency, advance credit, and payment reversal produce exact balances',
        () async {
      final user = await auth.signUp(
        email: 'owner7@farm.in',
        password: 'password123',
        displayName: 'Owner',
      );
      final farm = await repo.createFarm(
        ownerUid: user.uid,
        ownerEmail: user.email,
        name: 'Payment Farm',
        ownerName: 'Owner',
        phoneNumber: '9876500007',
        address: '',
        defaultPricePerLitrePaise: 6000,
        preferredDueDay: 5,
        languageCode: 'en',
        timeZone: 'Asia/Kolkata',
      );
      final cust = await repo.saveCustomer(
        customer: Customer(
          id: 'c1',
          farmId: farm.id,
          name: 'Cust',
          defaultMorningMl: 1000,
          defaultEveningMl: 0,
          pricePerLitrePaise: 6000,
          createdAt: DateTime(2026, 1, 1),
        ),
        actorUid: user.uid,
      );
      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: CustomerDelivery.makeId(cust.id, '2026-01-10', MilkShift.morning),
            farmId: farm.id,
            customerId: cust.id,
            dateKey: '2026-01-10',
            shift: MilkShift.morning,
            expectedMl: 10000,
            quantityMl: 10000,
            ratePerLitrePaise: 6000,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 1, 10),
          ),
        ],
        actorUid: user.uid,
      );
      final inv = await repo.finalizeInvoice(
        farmId: farm.id,
        customerId: cust.id,
        year: 2026,
        month: 1,
        actorUid: user.uid,
      );
      expect(inv.remainingPaise, 60000);

      // Overpay Rs 700 -> Rs 600 settles invoice, Rs 100 stored as advance credit
      final res1 = await repo.recordPayment(
        farmId: farm.id,
        customerId: cust.id,
        amountPaise: 70000,
        paymentDate: DateTime(2026, 2, 1),
        method: PaymentMethod.upi,
        reference: 'UPI-700',
        notes: 'Overpaid',
        targetInvoiceId: inv.id,
        idempotencyKey: 'idem-700',
        actorUid: user.uid,
      );
      expect(res1.wasDuplicate, isFalse);
      expect(res1.updatedInvoices.first.status, InvoiceStatus.paid);
      expect(res1.updatedInvoices.first.remainingPaise, 0);
      expect(res1.updatedCustomer.creditBalancePaise, 10000);

      // Retry same idempotencyKey -> ignored safely
      final resDup = await repo.recordPayment(
        farmId: farm.id,
        customerId: cust.id,
        amountPaise: 70000,
        paymentDate: DateTime(2026, 2, 1),
        method: PaymentMethod.upi,
        reference: 'UPI-700',
        notes: 'Overpaid',
        targetInvoiceId: inv.id,
        idempotencyKey: 'idem-700',
        actorUid: user.uid,
      );
      expect(resDup.wasDuplicate, isTrue);

      // Reverse payment -> restores Rs 600 invoice remaining & clears Rs 100 credit
      await repo.reversePayment(
        farmId: farm.id,
        paymentId: res1.payment.id,
        reason: 'Wrong customer selected',
        actorUid: user.uid,
      );
      final invAfterRev = (await repo.getInvoices(farm.id, user.uid)).first;
      final custAfterRev = (await repo.getCustomers(farm.id, user.uid)).first;
      expect(invAfterRev.remainingPaise, 60000);
      expect(custAfterRev.creditBalancePaise, 0);
    });

    test('8. Staff cannot post payments and one farm cannot access another farm',
        () async {
      final ownerA = await auth.signUp(
        email: 'ownerA@farm.in',
        password: 'password123',
        displayName: 'Owner A',
      );
      final farmA = await repo.createFarm(
        ownerUid: ownerA.uid,
        ownerEmail: ownerA.email,
        name: 'Farm A',
        ownerName: 'Owner A',
        phoneNumber: '9800000001',
        address: '',
        defaultPricePerLitrePaise: 6500,
        preferredDueDay: 5,
        languageCode: 'en',
        timeZone: 'Asia/Kolkata',
      );
      await repo.addMemberDirect(
        farmId: farmA.id,
        member: FarmMember(
          uid: 'staff_uid',
          farmId: farmA.id,
          email: 'staff@farm.in',
          displayName: 'Staff',
          role: FarmRole.staff,
          joinedAt: DateTime(2026, 1, 1),
        ),
        actorUid: ownerA.uid,
      );

      final custA = await repo.saveCustomer(
        customer: Customer(
          id: 'custA',
          farmId: farmA.id,
          name: 'Cust A',
          defaultMorningMl: 1000,
          defaultEveningMl: 0,
          pricePerLitrePaise: 6500,
          createdAt: DateTime(2026, 1, 1),
        ),
        actorUid: 'staff_uid', // Staff CAN add customers / log deliveries
      );

      // Staff CANNOT post payments
      await expectLater(
        () => repo.recordPayment(
          farmId: farmA.id,
          customerId: custA.id,
          amountPaise: 10000,
          paymentDate: DateTime(2026, 1, 20),
          method: PaymentMethod.cash,
          reference: '',
          notes: '',
          targetInvoiceId: null,
          idempotencyKey: 'staff-attempt',
          actorUid: 'staff_uid',
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      // Another farm owner CANNOT read Farm A data
      const outsider = UserAccount(
        uid: 'outsider_uid',
        email: 'outsider@otherfarm.in',
        displayName: 'Outsider',
        emailVerified: true,
      );
      await expectLater(
        () => repo.getCustomers(farmA.id, outsider.uid),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test(
        '9. Offline drafts show Pending Sync state, sync without duplicates, and detect conflicts',
        () async {
      final user = await auth.signUp(
        email: 'owner9@farm.in',
        password: 'password123',
        displayName: 'Owner',
      );
      final farm = await repo.createFarm(
        ownerUid: user.uid,
        ownerEmail: user.email,
        name: 'Offline Farm',
        ownerName: 'Owner',
        phoneNumber: '9800000009',
        address: '',
        defaultPricePerLitrePaise: 6500,
        preferredDueDay: 5,
        languageCode: 'en',
        timeZone: 'Asia/Kolkata',
      );
      final cust = await repo.saveCustomer(
        customer: Customer(
          id: 'c1',
          farmId: farm.id,
          name: 'Offline Cust',
          defaultMorningMl: 2000,
          defaultEveningMl: 0,
          pricePerLitrePaise: 6500,
          createdAt: DateTime(2026, 1, 1),
        ),
        actorUid: user.uid,
      );

      // Go offline
      repo.setOnlineStatus(false);
      final dId = CustomerDelivery.makeId(cust.id, '2026-04-01', MilkShift.morning);
      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          CustomerDelivery(
            id: dId,
            farmId: farm.id,
            customerId: cust.id,
            dateKey: '2026-04-01',
            shift: MilkShift.morning,
            expectedMl: 2000,
            quantityMl: 2000,
            ratePerLitrePaise: 6500,
            status: DeliveryStatus.delivered,
            recordedByUid: user.uid,
            updatedAt: DateTime(2026, 4, 1),
          ),
        ],
        actorUid: user.uid,
      );

      final offlineStatus = await repo.getSyncStatus(farm.id);
      expect(offlineStatus.isOnline, isFalse);
      expect(offlineStatus.pendingCount, 1);
      final savedOffline = (await repo.getDeliveries(farm.id, user.uid)).first;
      expect(savedOffline.syncState, SyncRecordState.pendingSync);

      // Server blocks billing while offline
      await expectLater(
        () => repo.finalizeInvoice(
          farmId: farm.id,
          customerId: cust.id,
          year: 2026,
          month: 4,
          actorUid: user.uid,
        ),
        throwsA(isA<OfflineBlockedException>()),
      );

      // Come back online & sync (no duplicate delivery created)
      repo.setOnlineStatus(true);
      final syncedStatus = await repo.syncPending(farm.id, user.uid);
      expect(syncedStatus.pendingCount, 0);
      expect(syncedStatus.failedCount, 0);
      final deliveriesAfterSync = await repo.getDeliveries(farm.id, user.uid);
      expect(deliveriesAfterSync.length, 1);
      expect(deliveriesAfterSync.first.syncState, SyncRecordState.synced);

      // Simulate offline edit conflicting with a newer confirmed server version
      repo.setOnlineStatus(false);
      await repo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: [
          deliveriesAfterSync.first.copyWith(quantityMl: 3000),
        ],
        actorUid: user.uid,
      );
      repo.simulateRemoteDeliveryConfirmation(
        farmId: farm.id,
        deliveryId: dId,
        newServerVersion: 99,
      );
      repo.setOnlineStatus(true);
      final conflictStatus = await repo.syncPending(farm.id, user.uid);
      expect(conflictStatus.failedCount, 1);
      final afterConflict = (await repo.getDeliveries(farm.id, user.uid)).first;
      expect(afterConflict.syncState, SyncRecordState.failed);
    });
  });
}
