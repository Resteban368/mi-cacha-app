import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/cash_limit.dart';
import '../../domain/repositories/cash_limit_repository.dart';

/// Tope de efectivo en la API (`/business/cash/limit`).
class CashLimitApiDataSource implements CashLimitRepository {
  const CashLimitApiDataSource(this._dio);

  final Dio _dio;

  static const _path = '/business/cash/limit';

  @override
  Future<CashLimit> get() async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>(_path),
    );
    return fromJson(response.data ?? const {});
  }

  @override
  Future<CashLimit> save(CashLimit limit) async {
    final response = await apiCall(
      () => _dio.put<Map<String, dynamic>>(
        _path,
        data: {'limit': limit.limit, 'warnPercent': limit.warnPercent},
      ),
    );
    return fromJson(response.data ?? const {});
  }

  static CashLimit fromJson(Map<String, dynamic> json) => CashLimit(
    limit: (json['limit'] as num?)?.round(),
    warnPercent:
        (json['warnPercent'] as num?)?.toInt() ?? CashLimit.defaultWarnPercent,
  );
}
