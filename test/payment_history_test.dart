import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/providers/activity_provider.dart';
import 'package:mobile/screens/my_payments_screen.dart';
import 'package:mobile/widgets/payment_receipt.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

// Guide step 80: E2 booked for ₹530 and cancelled, then booked again with ORG10
// for ₹480 and cancelled. Both bookings use the same payments row.
Map<String, dynamic> _live({String? capture = 'pay_2', String? refund = 'rfnd_2'}) => {
  'id': 'row',
  'amount': 48000,
  'status': 'refunded',
  'refund_status': 'processed',
  'refunded_amount': 45000,
  'razorpay_payment_id': capture,
  'razorpay_refund_id': refund,
  'created_at': '2026-12-25T06:47:50Z',
};

Map<String, dynamic> _refund(
  int n, {
  int amount = 50000,
  String status = 'processed',
  Map<String, dynamic>? sale,
  Map<String, dynamic> more = const {},
}) => {
  'id': 'hist-$n',
  'payment_id': 'row',
  'amount': amount,
  'refund_amount': amount,
  'payment_amount': 53000,
  'platform_fee': 3000,
  'refund_status': status,
  'razorpay_payment_id': 'pay_$n',
  'razorpay_refund_id': 'rfnd_$n',
  'source': 'live',
  'created_at': '2026-12-25T06:4$n:09Z',
  'payment_sales': sale,
  ...more,
};

const _org10Sale = {
  'gross_amount': 48000,
  'platform_fee': 3000,
  'platform_fee_gst': 0,
  'base_ticket_amount': 50000,
  'customer_ticket_amount': 45000,
  'discount_amount': 5000,
  'coupon_code_snapshot': 'ORG10',
  'razorpay_order_id': 'order_1',
  'captured_at': '2026-12-25T06:31:22Z',
};

/// ₹500 ticket with a 100% coupon: only the ₹30 fee was paid, so ₹0 goes back.
Map<String, dynamic> _coveredSale(String code) => {
  ..._org10Sale,
  'gross_amount': 3000,
  'customer_ticket_amount': 0,
  'discount_amount': 50000,
  'coupon_code_snapshot': code,
};
Map<String, dynamic> _nothingBack(int n, String code, {String? status = 'processed'}) => {
  ..._refund(n, amount: 0, sale: _coveredSale(code), more: {'razorpay_refund_id': null}),
  'refund_status': status,
};

/// The same booking while the payments row still describes it. The organizer's
/// share is ₹500 for a Chigzo coupon and ₹0 for the organizer's own.
Map<String, dynamic> _coveredLive(int share) => {
  ..._live(capture: 'pay_5', refund: null),
  'amount': 3000,
  'platform_fee': 3000,
  'organizer_share': share,
  'customer_ticket_amount': 0,
  'refunded_amount': 0,
  'refund_claim_at': '2026-12-25T08:26:02Z',
};
Map<String, dynamic> _paid(String id) => {
  ..._live(capture: 'pay_$id', refund: null),
  'id': id,
  'amount': 53000,
  'platform_fee': 3000,
  'status': 'success',
  'refund_status': null,
  'refunded_amount': null,
};

Future<void> _pumpList(WidgetTester tester, List<Map<String, dynamic>> payments) async {
  tester.view.physicalSize = const Size(720, 6000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [myPaymentsProvider.overrideWith((ref) async => payments)],
      child: const MaterialApp(home: MyPaymentsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('step 95: 2 paid, 5 refunded and 2 cancelled with no refund due', (tester) async {
    final list = mergePaymentHistory(
      [_paid('a'), _paid('b')],
      [
        for (final n in [1, 2, 3, 4, 7]) _refund(n),
        _nothingBack(5, 'CHZ100'),
        _nothingBack(6, 'ORG100'),
      ],
    );
    await _pumpList(tester, list);
    expect(find.text('9 payments'), findsOneWidget);
    expect(find.text('2 paid · 5 refunded · 2 cancelled with no refund due'), findsOneWidget);
    expect(find.text(noRefundDueLabel), findsNWidgets(2));
    expect(find.text('Refunded'), findsNWidgets(5));
    expect(find.text('₹30'), findsNWidgets(2));
    expect(find.text('Free'), findsNothing);
  });

  testWidgets('the latest booking shows what was paid, for either coupon', (tester) async {
    for (final share in [50000, 0]) {
      await _pumpList(tester, [_coveredLive(share)]);
      expect(find.text('₹30'), findsOneWidget);
      expect(find.text(noRefundDueLabel), findsOneWidget);
      expect(find.text('Free'), findsNothing);
      expect(find.text('₹500'), findsNothing);
    }
  });

  test('a booking with no refund due keeps its own figures', () {
    for (final code in ['CHZ100', 'ORG100']) {
      final p = refundHistoryAsPayment(_nothingBack(5, code));
      expect(hasNoRefundDue(p), isTrue);
      expect(
        [p['amount'], p['base_ticket_amount'], p['discount_amount'], p['refunded_amount']],
        [3000, 50000, 50000, 0],
      );
      expect(p['coupon_code_snapshot'], code);
      expect(p['razorpay_payment_id'], 'pay_5');
      expect(p['created_at'], '2026-12-25T06:31:22Z');
      expect(cancelledAtOf(p), DateTime.parse('2026-12-25T06:45:09Z'));
    }
  });

  test('only a completed, recorded ₹0 means no refund is due', () {
    for (final status in ['requested', 'pending', 'queued', 'failed', null]) {
      expect(hasNoRefundDue(refundHistoryAsPayment(_nothingBack(5, 'CHZ100', status: status))), isFalse);
    }
    for (final changed in [
      {'refunded_amount': null},
      {'refund_status': null},
      {'refund_status': 'failed'},
      {'razorpay_refund_id': 'rfnd_5'},
      {'amount': 53000},
      {'amount': 106, 'platform_fee': 6, 'refunded_amount': 100},
    ]) {
      expect(hasNoRefundDue({..._coveredLive(0), ...changed}), isFalse, reason: '$changed');
    }
    expect(hasNoRefundDue(_coveredLive(0)), isTrue);
  });

  test('the refund shown is the recorded one, and only a missing one is worked out', () {
    final p = {..._coveredLive(50000), 'amount': 48000, 'customer_ticket_amount': 45000};
    expect(refundAmountOf({...p, 'refunded_amount': 0}), 0);
    expect(refundAmountOf({...p, 'refunded_amount': 923}), 923);
    // A Chigzo coupon: the organizer earned ₹500 but the customer paid ₹450.
    expect(refundAmountOf({...p, 'refunded_amount': null}), 45000);
    expect(refundAmountOf({...p, 'refund_status': null}), isNull);
    expect(
      refundAmountOf({'refund_status': 'pending', 'amount': 53000, 'platform_fee': 3000}),
      53000,
    );
  });

  test('the cancellation time is the ticket\'s own, never a later booking\'s', () {
    DateTime? at(String deleted) => cancelledAtOf({
      ..._coveredLive(0),
      'registrations': {'status': 'cancelled', 'deleted_at': deleted},
    });
    expect(at('2026-12-25T08:20:00Z'), DateTime.parse('2026-12-25T08:20:00Z'));
    expect(at('2026-12-25T09:20:00Z'), DateTime.parse('2026-12-25T08:26:02Z'));
  });

  testWidgets('the receipt explains why nothing goes back', (tester) async {
    tester.view.physicalSize = const Size(720, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PaymentReceipt(
            status: 'refunded',
            refundStatus: 'processed',
            amountPaise: 3000,
            platformFeePaise: 3000,
            baseTicketPaise: 50000,
            customerTicketPaise: 0,
            discountPaise: 50000,
            couponCode: 'CHZ100',
            refundedAmountPaise: 0,
            noRefundDue: true,
            cancelledAtText: '25/12/2026 13:56',
            eventTitle: 'E2',
            paymentId: 'pay_5',
            createdAtText: '25/12/2026 13:46',
          ),
        ),
      ),
    );
    for (final text in [
      noRefundDueLabel,
      'You paid only the platform fee of ₹30, which is not refundable, so no refund is due.',
      'Coupon discount (CHZ100)',
      '− ₹500',
      'Refund due',
      '₹0',
      'pay_5',
      'Cancelled on',
      '25/12/2026 13:56',
      '25/12/2026 13:46',
    ]) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    expect(find.textContaining('Refunded'), findsNothing);
    expect(find.text('Refund ID'), findsNothing);
  });

  test('both bookings of one event are listed once each', () {
    final list = mergePaymentHistory([_live()], [_refund(2, amount: 45000), _refund(1)]);
    expect(list.map((p) => p['razorpay_payment_id']), ['pay_2', 'pay_1']);
    expect(list.map((p) => p['refunded_amount']), [45000, 50000]);
    expect(list.map((p) => p['amount']), [48000, 53000]);
  });

  test('repeated rebooking keeps every earlier refund', () {
    final pending = {..._live(capture: null, refund: null), 'status': 'pending', 'refund_status': null};
    final list = mergePaymentHistory([pending], [for (var n = 1; n <= 6; n++) _refund(n)]);
    expect(list, hasLength(7));
    expect(list.map((p) => p['razorpay_payment_id']).toSet(), hasLength(7));
  });

  test('several refund records of one payment stay one entry', () {
    final list = mergePaymentHistory([_live()], [
      _refund(1, status: 'failed', more: {'razorpay_refund_id': 'rfnd_x'}),
      _refund(1),
      _refund(2, status: 'failed', more: {'razorpay_refund_id': 'rfnd_y'}),
    ]);
    expect(list, hasLength(2));
    expect(list.last['refund_status'], 'processed');
  });

  test('an earlier booking keeps its own coupon, fee and price', () {
    final p = refundHistoryAsPayment(_refund(1, amount: 45000, sale: _org10Sale));
    expect(p['amount'], 48000);
    expect(p['coupon_code_snapshot'], 'ORG10');
    expect(p['discount_amount'], 5000);
    expect(p['base_ticket_amount'], 50000);
    expect(p['platform_fee'], 3000);
    expect(p['refunded_amount'], 45000);
    expect(p['razorpay_payment_id'], 'pay_1');
    expect(p['razorpay_refund_id'], 'rfnd_1');
    expect(p['created_at'], '2026-12-25T06:31:22Z');
  });

  test('a second payment for one ticket shows the amount received', () {
    final p = refundHistoryAsPayment(
      _refund(1, amount: 53000, more: {'source': 'extra_capture', 'payment_amount': 48000}),
    );
    expect(p['amount'], 53000);
    expect(p['refunded_amount'], 53000);
    expect(p['platform_fee'], isNull);
  });

  test('each booking shows only its own activity', () {
    Map<String, dynamic> note(String type, String at, [String? refund]) => {
      'type': type,
      'created_at': at,
      'payload': {'payment_id': 'row', 'refund_id': ?refund},
    };
    final notes = [
      note('refund_initiated', '2026-12-25T06:41:12Z'),
      note('refund_completed', '2026-12-25T06:41:46Z', 'rfnd_1'),
      note('refund_initiated', '2026-12-25T06:54:57Z'),
      note('refund_completed', '2026-12-25T06:55:32Z', 'rfnd_2'),
    ];
    final sales = [
      {'razorpay_payment_id': 'pay_1', 'created_at': '2026-12-25T06:31:22Z'},
      {'razorpay_payment_id': 'pay_2', 'created_at': '2026-12-25T06:48:22Z'},
    ];
    List<Map<String, dynamic>> of(int n) => timelineOfBooking(
      notes,
      capture: 'pay_$n',
      refundId: 'rfnd_$n',
      startedAt: null,
      sales: sales,
    );
    expect(of(1), notes.sublist(0, 2));
    expect(of(2), notes.sublist(2));
  });

  test('an older backend still answers, and a real failure is not hidden', () async {
    final asked = <String>[];
    final rows = await withoutSaleIfMissing((columns) async {
      asked.add(columns);
      if (columns.contains('payment_sales')) {
        throw const PostgrestException(message: 'no such column', code: '42703');
      }
      return ['ok'];
    });
    expect(rows, ['ok']);
    expect(asked, ['$refundHistoryColumns, $refundSaleColumns', refundHistoryColumns]);
    await expectLater(
      withoutSaleIfMissing<int>((_) async => throw const PostgrestException(message: 'timeout', code: '57014')),
      throwsA(isA<PostgrestException>()),
    );
  });

  testWidgets('the receipt shows that booking and its references', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PaymentReceipt(
            status: 'refunded',
            refundStatus: 'processed',
            amountPaise: 48000,
            platformFeePaise: 3000,
            baseTicketPaise: 50000,
            customerTicketPaise: 45000,
            discountPaise: 5000,
            couponCode: 'ORG10',
            refundedAmountPaise: 45000,
            eventTitle: 'E2',
            paymentId: 'pay_1',
            refundId: 'rfnd_1',
          ),
        ),
      ),
    );
    for (final text in ['pay_1', 'rfnd_1', 'Coupon discount (ORG10)', '₹480', '₹500', '₹30']) {
      expect(find.text(text), findsWidgets, reason: text);
    }
  });
}
