import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/rate_model.dart';
import '../../data/repositories/rate_repository.dart';
import 'auth_provider.dart';

final rateRepositoryProvider = Provider<RateRepository>((ref) {
  return RateRepository(ref.read(apiClientProvider));
});

final ratesProvider = FutureProvider<List<Rate>>((ref) async {
  return ref.read(rateRepositoryProvider).getRates();
});
