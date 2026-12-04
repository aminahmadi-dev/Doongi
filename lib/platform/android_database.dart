import 'package:drift/backends.dart';
import 'package:flutter/services.dart';

const androidDatabaseChannel = MethodChannel('app.doongi/android-database');

QueryExecutor openAndroidDatabase() =>
    DelegatedDatabase(_AndroidDatabase(), isSequential: true);

class _AndroidDatabase extends DatabaseDelegate {
  int? _connection;

  @override
  bool get isOpen => _connection != null;

  @override
  final transactionDelegate = const NoTransactionDelegate();

  @override
  DbVersionDelegate get versionDelegate => _AndroidVersion(this);

  @override
  Future<void> open(QueryExecutorUser db) async {
    _connection = await androidDatabaseChannel.invokeMethod<int>('open');
    if (_connection == null) {
      throw PlatformException(
        code: 'DB-open',
        message: 'No database connection',
      );
    }
  }

  @override
  Future<void> close() async {
    await _invoke<void>('close');
    _connection = null;
  }

  Future<T?> _invoke<T>(
    String method, [
    Map<String, Object?> values = const {},
  ]) => androidDatabaseChannel.invokeMethod<T>(method, {
    'connection': _connection,
    ...values,
  });

  Map<String, Object?> _query(String sql, List<Object?> args) => {
    'sql': sql,
    'args': args,
  };

  @override
  Future<QueryResult> runSelect(String statement, List<Object?> args) async {
    final result = (await _invoke<List<Object?>>(
      'select',
      _query(statement, args),
    ))!;
    return QueryResult(
      (result[0] as List<Object?>).cast<String>(),
      (result[1] as List<Object?>).cast<List<Object?>>(),
    );
  }

  @override
  Future<int> runInsert(String statement, List<Object?> args) async =>
      (await _invoke<int>('insert', _query(statement, args)))!;

  @override
  Future<int> runUpdate(String statement, List<Object?> args) async =>
      (await _invoke<int>('update', _query(statement, args)))!;

  @override
  Future<void> runCustom(String statement, List<Object?> args) =>
      _invoke<void>('execute', _query(statement, args));
}

class _AndroidVersion extends DynamicVersionDelegate {
  const _AndroidVersion(this.database);
  final _AndroidDatabase database;

  @override
  Future<int> get schemaVersion async =>
      (await database._invoke<int>('getVersion'))!;

  @override
  Future<void> setSchemaVersion(int version) =>
      database._invoke<void>('setVersion', {'version': version});
}
