/// Razorpay Checkout display name.
///
/// The Key ID is never stored here. Checkout reads `keyId` from
/// `POST /api/billing/razorpay/create-order`. The Key Secret stays on the server.
abstract final class RazorpayConfig {
  RazorpayConfig._();

  static const String companyName = String.fromEnvironment(
    'RAZORPAY_COMPANY_NAME',
    defaultValue: 'Qobo1live',
  );
}
