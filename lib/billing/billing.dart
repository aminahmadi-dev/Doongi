import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum BillingStatus { free, active, pending, unavailable }

class BillingOffer {
  const BillingOffer(this.status, this.price, {this.annualExpiry});
  final BillingStatus status;
  final String? price;
  final DateTime? annualExpiry;

  bool get hasAnnualAccess =>
      status == BillingStatus.active &&
      (annualExpiry?.isAfter(DateTime.now()) ?? false);
}

abstract interface class BillingAdapter {
  Future<BillingOffer> offer();
  Future<BillingOffer> purchase();
  Future<BillingOffer> restore();
}

class PlatformBillingAdapter implements BillingAdapter {
  static const _channel = MethodChannel('app.doongi/billing');
  Future<BillingOffer> _invoke(String method) async {
    if (appFlavor == 'offline') {
      return const BillingOffer(BillingStatus.unavailable, null);
    }
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(method);
      final status = BillingStatus.values
          .where((status) => status.name == result?['status'])
          .firstOrNull;
      return BillingOffer(
        status ?? BillingStatus.unavailable,
        result?['price'] as String?,
        annualExpiry: switch (result?['annualExpiryMillis']) {
          final int epoch => DateTime.fromMillisecondsSinceEpoch(
            epoch,
            isUtc: true,
          ),
          _ => null,
        },
      );
    } on MissingPluginException {
      return const BillingOffer(BillingStatus.unavailable, null);
    }
  }

  @override
  Future<BillingOffer> offer() => _invoke('offer');
  @override
  Future<BillingOffer> purchase() => _invoke('purchase');
  @override
  Future<BillingOffer> restore() => _invoke('restore');
}

final billingProvider = Provider<BillingAdapter>(
  (ref) => PlatformBillingAdapter(),
);
final offerProvider = FutureProvider<BillingOffer>(
  (ref) => ref.watch(billingProvider).offer(),
);
