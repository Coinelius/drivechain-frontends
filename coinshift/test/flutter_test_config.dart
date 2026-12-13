import 'dart:async';
import 'dart:io';

/// Lets a test reach only the servers it binds, never a node of the real install.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  IOOverrides.global = _OwnServersOnly();
  await testMain();
}

final class _OwnServersOnly extends IOOverrides {
  final _bound = <int>{};

  @override
  Future<ServerSocket> serverSocketBind(
    address,
    int port, {
    int backlog = 0,
    bool v6Only = false,
    bool shared = false,
  }) async {
    final server = await super.serverSocketBind(address, port, backlog: backlog, v6Only: v6Only, shared: shared);
    _bound.add(server.port);
    return server;
  }

  @override
  Future<Socket> socketConnect(host, int port, {sourceAddress, int sourcePort = 0, Duration? timeout}) =>
      _bound.contains(port)
      ? super.socketConnect(host, port, sourceAddress: sourceAddress, sourcePort: sourcePort, timeout: timeout)
      : _refuse(port);

  @override
  Future<ConnectionTask<Socket>> socketStartConnect(host, int port, {sourceAddress, int sourcePort = 0}) =>
      _bound.contains(port)
      ? super.socketStartConnect(host, port, sourceAddress: sourceAddress, sourcePort: sourcePort)
      : _refuse(port);

  Future<Never> _refuse(int port) =>
      Future.error(SocketException('Connection refused: tests reach only servers they bind', port: port));
}
