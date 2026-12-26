import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/providers/activity_provider.dart';
import 'package:mobile/screens/my_payments_screen.dart';
import 'package:mobile/screens/payment_detail_screen.dart';
import 'package:mobile/widgets/payment_receipt.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// The refund amount and its wording, on the real list and details screens. Only
// the server's answers are made up. ₹500 ticket + ₹30 platform fee.

/// Paid, but it never became a ticket: `organizer_share` stays empty while the
/// ticket price of the order is still there. All of it goes back.
const _unbooked = <String, dynamic>{
  'id': 'row',
  'status': 'failed',
  'amount': 53000,
  'platform_fee': 3000,
  'base_ticket_amount': 50000,
  'customer_ticket_amount': 50000,
  'organizer_share': null,
  'refunded_amount': null,
  'razorpay_payment_id': 'pay_1',
  'razorpay_refund_id': null,
  'created_at': '2026-12-25T06:47:50Z',
};

/// A confirmed ticket: only the ticket price goes back.
final _booked = <String, dynamic>{..._unbooked, 'status': 'refunded', 'organizer_share': 50000};

/// ₹500 ticket with a 10% Chigzo coupon: the organizer earned ₹500, the customer paid ₹450.
final _bookedWithCoupon = <String, dynamic>{
  ..._booked,
  'amount': 48000,
  'customer_ticket_amount': 45000,
  'discount_amount': 5000,
};

/// A 100% coupon: only the fee was paid.
final _nothingDue = <String, dynamic>{
  ..._booked,
  'amount': 3000,
  'customer_ticket_amount': 0,
  'discount_amount': 50000,
  'refund_status': 'processed',
  'refunded_amount': 0,
};

const _registration = {
  'status': 'cancelled',
  'deleted_at': '2026-12-25T07:00:00Z',
  'events': {'title': 'E2', 'start_date': '2026-12-30T06:00:00Z', 'status': 'published'},
};

/// An archived refund, as the server sends it.
Map<String, dynamic> _archived(int refund, {int paid = 53000, int ticket = 50000}) => {
  'id': 'hist',
  'payment_id': 'row',
  'amount': refund,
  'refund_amount': refund,
  'payment_amount': paid,
  'platform_fee': 3000,
  'refund_status': 'processed',
  'razorpay_payment_id': 'pay_1',
  'razorpay_refund_id': refund == 0 ? null : 'rfnd_1',
  'source': 'live',
  'created_at': '2026-12-25T07:00:00Z',
  'payment_sales': {
    'gross_amount': paid,
    'platform_fee': 3000,
    'base_ticket_amount': 50000,
    'customer_ticket_amount': ticket,
    'discount_amount': 50000 - ticket,
    'captured_at': '2026-12-25T06:47:50Z',
  },
};

class _MemoryStorage implements GotrueAsyncStorage {
  final _store = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _store[key];
  @override
  Future<void> setItem({required String key, required String value}) async => _store[key] = value;
  @override
  Future<void> removeItem({required String key}) async => _store.remove(key);
}

/// What the made-up server answers for a payment.
Map<String, dynamic> _row = {};

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 5000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Future<void> _openList(WidgetTester tester, Map<String, dynamic> payment) async {
  _tall(tester);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        myPaymentsProvider.overrideWith((ref) async => [{...payment, 'registrations': _registration}]),
      ],
      child: const MaterialApp(home: MyPaymentsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openDetails(WidgetTester tester, Map<String, dynamic> row, {bool history = false}) async {
  _tall(tester);
  _row = {...row, 'registrations': _registration};
  await tester.pumpWidget(
    MaterialApp(
      home: history
          ? PaymentDetailScreen(key: UniqueKey(), historyId: 'hist')
          : PaymentDetailScreen(key: UniqueKey(), paymentId: 'row'),
    ),
  );
  await tester.pumpAndSettle();
}

/// The figure at the top of the receipt.
int? _headline(WidgetTester tester) =>
    tester.widget<PaymentReceipt>(find.byType(PaymentReceipt)).refundedAmountPaise;

void main() {
  setUpAll(() async {
    await Supabase.initialize(
      url: 'http://127.0.0.1:1',
      publishableKey: 'fake-publishable-key',
      httpClient: MockClient((request) async {
        final one = const ['payments', 'payment_refund_history'].contains(request.url.pathSegments.last);
        return http.Response(
          jsonEncode(one ? _row : <Object>[]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
          request: request,
        );
      }),
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryStorage(),
        detectSessionInUri: false,
      ),
    );
  });

  const waiting = ['requested', 'pending', 'queued'];

  test('without a recorded amount: everything if there was no ticket, else the ticket price', () {
    for (final status in [...waiting, 'failed', 'processed']) {
      final s = {'refund_status': status};
      expect(refundAmountOf({..._unbooked, ...s}), 53000, reason: status);
      expect(refundAmountOf({..._booked, ...s}), 50000, reason: status);
      expect(refundAmountOf({..._bookedWithCoupon, ...s}), 45000, reason: status);
      // Older rows without the ticket price: what was paid minus the fee.
      expect(refundAmountOf({..._booked, ...s, 'customer_ticket_amount': null}), 50000);
    }
    expect(refundAmountOf(_unbooked), isNull);
    expect(refundAmountOf(_booked), isNull);
  });

  test('a recorded amount always comes first, also ₹0', () {
    for (final p in [_unbooked, _booked, _bookedWithCoupon]) {
      for (final recorded in [0, 923, 53000]) {
        expect(refundAmountOf({...p, 'refund_status': 'processed', 'refunded_amount': recorded}), recorded);
      }
    }
  });

  // status -> label on the list, title of the receipt, label of its refund line
  const wording = {
    'requested': ('Refund requested', 'Refund in progress', 'Refund (processing)'),
    'queued': ('Refund queued', 'Refund in progress', 'Refund (processing)'),
    'pending': ('Refund initiated', 'Refund in progress', 'Refund (processing)'),
    'failed': ('Refund failed', 'Refund failed', 'Refund (failed)'),
    'processed': ('Refunded', 'Refunded', 'Refunded to you'),
  };

  // name, payment, what goes back, what was paid
  final cases = [
    ('never a ticket', _unbooked, 53000, '₹530', '₹530'),
    ('confirmed ticket', _booked, 50000, '₹500', '₹530'),
    ('confirmed ticket with a coupon', _bookedWithCoupon, 45000, '₹450', '₹480'),
  ];

  for (final (name, payment, due, dueText, paidText) in cases) {
    testWidgets('payment history, $name: amount and status', (tester) async {
      for (final MapEntry(key: status, value: (label, _, _)) in wording.entries) {
        await _openList(tester, {...payment, 'refund_status': status});
        // A failed refund shows what was paid.
        final shown = status == 'failed' ? paidText : dueText;
        expect(find.text(shown), findsOneWidget, reason: status);
        if (dueText != paidText) {
          expect(find.text(shown == dueText ? paidText : dueText), findsNothing, reason: status);
        }
        expect(find.text(label), findsOneWidget, reason: status);
      }
    });

    testWidgets('payment details, $name: amount, status and title', (tester) async {
      for (final MapEntry(key: status, value: (_, title, line)) in wording.entries) {
        await _openDetails(tester, {...payment, 'refund_status': status});
        expect(_headline(tester), due, reason: status);
        expect(find.text(dueText), findsWidgets, reason: status);
        expect(find.text(title), findsWidgets, reason: status);
        // A completed refund says so under the figure at the top as well.
        expect(find.text(line), findsNWidgets(status == 'processed' ? 2 : 1), reason: status);
        expect(find.text('Payment details'), findsWidgets);
        expect(find.text('Refund details'), findsNothing);
      }
    });
  }

  testWidgets('a recorded refund is shown as recorded on both screens', (tester) async {
    final p = {..._unbooked, 'refund_status': 'pending', 'refunded_amount': 52000, 'razorpay_refund_id': 'rfnd_1'};
    await _openList(tester, p);
    expect(find.text('₹520'), findsOneWidget);
    await _openDetails(tester, p);
    expect(_headline(tester), 52000);
  });

  testWidgets('a payment without a refund shows what was paid', (tester) async {
    final p = {..._booked, 'status': 'success'};
    await _openList(tester, p);
    expect(find.text('₹530'), findsOneWidget);
    await _openDetails(tester, p);
    expect(_headline(tester), isNull);
    expect(find.text('Payment Successful'), findsOneWidget);
  });

  testWidgets('no refund due: the fee paid, and no refund wording', (tester) async {
    await _openList(tester, _nothingDue);
    expect(find.text('₹30'), findsOneWidget);
    expect(find.text(noRefundDueLabel), findsOneWidget);
    await _openDetails(tester, _nothingDue);
    expect(find.text(noRefundDueLabel), findsWidgets);
    expect(find.text('Refunded'), findsNothing);
  });

  testWidgets('an earlier booking is titled "Refund details", unless no refund was due', (tester) async {
    await _openDetails(tester, _archived(50000), history: true);
    expect(find.text('Refund details'), findsWidgets);
    expect(find.text('Payment details'), findsNothing);
    expect(_headline(tester), 50000);
    expect(find.text('Refunded'), findsWidgets);

    await _openDetails(tester, _archived(0, paid: 3000, ticket: 0), history: true);
    expect(find.text('Payment details'), findsWidgets);
    expect(find.text('Refund details'), findsNothing);
    expect(find.text(noRefundDueLabel), findsWidgets);
  });
}
