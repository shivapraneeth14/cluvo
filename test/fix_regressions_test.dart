import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/payment_receipt.dart';

Widget _receipt({int? discount}) => MaterialApp(
  theme: CluvoTheme.lightTheme,
  home: Scaffold(
    body: PaymentReceipt(
      status: 'success',
      amountPaise: 42400,
      platformFeePaise: 2400,
      baseTicketPaise: 40000 + (discount ?? 0),
      customerTicketPaise: 40000,
      discountPaise: discount,
      eventTitle: 'Test Event',
    ),
  ),
);

void main() {
  testWidgets('the discounted price is shown only with a discount', (
    tester,
  ) async {
    await tester.pumpWidget(_receipt());
    expect(find.text('Ticket price'), findsOneWidget);
    expect(find.text('Discounted ticket'), findsNothing);
    await tester.pumpWidget(_receipt(discount: 10000));
    expect(find.text('Discounted ticket'), findsOneWidget);
    expect(find.text('Coupon discount'), findsOneWidget);
  });
}
