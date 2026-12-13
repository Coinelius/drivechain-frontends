import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:logger/logger.dart';
import 'package:path/path.dart' as p;
import 'package:sail_ui/sail_ui.dart';
import 'package:sidechain_core/gen/orchestrator/v1/orchestrator.pb.dart' as orch_pb;

/// Trimmed `coinshift_app_cli help` from a cargo build.
const _clapHelp = '''Usage: coinshift_app_cli [OPTIONS] <COMMAND>

Commands:
  balance
          Get balance in sats
  btc-header
          Get the BTC header with the specified hash, on any branch
  btc-header-tip
          Get the BTC header tip
  create-transfer-many
          Create a tx that transfers funds to each address in a JSON map of address to value in sats, such as `{"<address>": 1000}`
  relay-btc-headers
          Pull new BTC headers from the node's `--btc-rpc-url` and submit them
  swap-params
          Swap parameters of this network
  swap-regtest-pay-from-guest
          Regtest: pay a reservation from the BTC node's `guest` wallet
  help
          Print this message or the help of the given subcommand(s)

Options:
      --rpc-url <RPC_URL>  Base URL used for requests to the RPC server [default: http://localhost:6015]
      --timeout <TIMEOUT>  Timeout for RPC requests in seconds (default: 60)
  -v, --verbose            Enable verbose HTTP output
  -h, --help               Print help
  -V, --version            Print version
''';

class _FakeOrchestratorRPC extends OrchestratorRPC {
  _FakeOrchestratorRPC(this.paths) : super(host: '127.0.0.1', port: 1);

  final Map<String, String> paths;

  @override
  Future<orch_pb.ListBinariesResponse> listBinaries({bool forceBackend = false}) async {
    return orch_pb.ListBinariesResponse(
      binaries: [
        for (final e in paths.entries) orch_pb.BinaryStatusMsg(name: e.key, binaryPath: e.value),
      ],
    );
  }
}

void main() {
  group('parseHelp', () {
    test('reads only command names from a clap listing', () {
      expect(CLIConsole.parseHelp(_clapHelp), [
        'balance',
        'btc-header',
        'btc-header-tip',
        'create-transfer-many',
        'help',
        'relay-btc-headers',
        'swap-params',
        'swap-regtest-pay-from-guest',
      ]);
    });

    test('skips a clap description that starts lowercase', () {
      expect(CLIConsole.parseHelp('Commands:\n  balance\n          sats in the wallet\n'), ['balance']);
    });

    test('reads a clap listing with the description on the command line', () {
      const help =
          'Commands:\n  balance      Get balance in sats\n  swap-params  Swap parameters\n\nOptions:\n  -h, --help  Print help\n';
      expect(CLIConsole.parseHelp(help), ['balance', 'swap-params']);
    });

    test('reads a bitcoin-cli listing', () {
      const help =
          '== Blockchain ==\ngetbestblockhash\ngetblock "blockhash" ( verbosity )\n'
          '  continued usage\n\n== Wallet ==\nlistunspent ( minconf )\n';
      expect(CLIConsole.parseHelp(help), ['getbestblockhash', 'getblock', 'listunspent']);
    });

    test('reads a Go CLI listing', () {
      const help =
          'NAME:\n   drivechain-cli - Run a node\n\nUSAGE:\n   drivechain-cli [global options] command\n\n'
          'COMMANDS:\n   start    Start a binary\n   stop     Stop a binary\n\nGLOBAL OPTIONS:\n   --help  show help\n';
      expect(CLIConsole.parseHelp(help), ['start', 'stop']);
    });
  });

  test('coinshift-cli reaches the node on its offset port', () {
    expect(CoinShift().port, 6015);
    expect(CLIConsole.wrapArgs('coinshift-cli', ['swap-params']), [
      '--rpc-url',
      'http://127.0.0.1:${6015 + portOffset()}',
      'swap-params',
    ]);
  });

  group('discoverCLIs', () {
    late Directory tempDir;
    final suffix = Platform.isWindows ? '.exe' : '';

    setUpAll(() {
      if (!GetIt.I.isRegistered<Logger>()) {
        GetIt.I.registerSingleton<Logger>(Logger(level: Level.warning));
      }
    });

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cli-console-cargo-');
      await Directory(p.join(tempDir.path, 'app', 'assets', 'bin')).create(recursive: true);
      GetIt.I.registerSingleton<BinaryProvider>(
        BinaryProvider.test(appDir: Directory(p.join(tempDir.path, 'app')), binaries: const []),
      );
      GetIt.I.registerSingleton<OrchestratorRPC>(
        _FakeOrchestratorRPC({'coinshift': p.join(tempDir.path, 'release', 'coinshift_app$suffix')}),
      );
    });

    tearDown(() async {
      await GetIt.I.unregister<OrchestratorRPC>();
      await GetIt.I.unregister<BinaryProvider>();
      await tempDir.delete(recursive: true);
    });

    Future<File> seed(String name) async {
      final f = File(p.join(tempDir.path, 'release', '$name$suffix'));
      await f.create(recursive: true);
      await f.writeAsBytes([0]);
      return f;
    }

    test('finds the cargo-built coinshift CLI beside the daemon', () async {
      final cli = await seed('coinshift_app_cli');

      final results = await CLIConsole.discoverCLIs(sidechain: BinaryType.BINARY_TYPE_COINSHIFT);

      expect(results, {'coinshift-cli': cli.path});
    });

    test('prefers the release name beside the daemon', () async {
      await seed('coinshift_app_cli');
      final release = await seed('coinshift-cli');

      final results = await CLIConsole.discoverCLIs(sidechain: BinaryType.BINARY_TYPE_COINSHIFT);

      expect(results, {'coinshift-cli': release.path});
    });

    test('searches the bin dir for the release name only', () async {
      final stale = File(p.join(tempDir.path, 'app', 'assets', 'bin', 'coinshift', 'coinshift_app_cli$suffix'));
      await stale.create(recursive: true);

      final results = await CLIConsole.discoverCLIs(sidechain: BinaryType.BINARY_TYPE_COINSHIFT);

      expect(results, isEmpty);
    });

    test('skips a cargo-built CLI that gets no RPC address', () async {
      await GetIt.I.unregister<OrchestratorRPC>();
      GetIt.I.registerSingleton<OrchestratorRPC>(
        _FakeOrchestratorRPC({'photon': p.join(tempDir.path, 'release', 'photon_app$suffix')}),
      );
      await seed('photon_app_cli');

      final results = await CLIConsole.discoverCLIs(sidechain: BinaryType.BINARY_TYPE_PHOTON);

      expect(results, isEmpty);
    });
  });
}
