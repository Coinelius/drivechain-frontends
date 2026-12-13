import 'package:coinshift/coinshift_module.dart';
import 'package:get_it/get_it.dart';
import 'package:sail_ui/sail_ui.dart';
import 'package:sidechain_core/mocks/mocks.dart';

import 'btc_mock.dart';

/// An orchestrator whose BTC guest is at [height].
class GuestOrchestrator extends MockOrchestratorRPC {
  int height;
  int mined = 0;

  GuestOrchestrator(this.height);

  @override
  Future<BtcGuestStatus> getBtcGuest() async =>
      BtcGuestStatus()..mergeFromProto3Json({'configured': true, 'running': true, 'height': '$height'});

  @override
  Future<BtcGuestStatus> mineBtcGuest(int blocks) async {
    mined += blocks;
    height += blocks;
    return getBtcGuest();
  }
}

/// A swap id whose short form starts with [n] four times.
String swapId(int n) => '${n.toString().padLeft(2, '0') * 32}:0';

/// Registers a CoinShift node at BTC tip [tip], a guest at [guest] (default [tip]) and the swap views.
Future<MockCoinShiftRPC> setUpSwaps({int tip = 110, int? guest, int availableSats = 50000}) async {
  await GetIt.I.reset();
  final rpc = btcChainRPC(tip)
    ..walletBalance = CoinShiftWalletBalance(availableSats: availableSats, lockedInSwapsSats: 300000);
  GetIt.I.registerSingleton<CoinShiftRPC>(rpc);
  GetIt.I.registerSingleton<OrchestratorRPC>(GuestOrchestrator(guest ?? tip));
  registerSwapViews(GetIt.I);
  return rpc;
}

/// An offer with the regtest default terms.
SwapOffer swapOffer(
  String id, {
  bool mine = false,
  int l2Burials = 3,
  SwapOfferState state = SwapOfferState.offered,
  int btcSats = 50000,
  bool addressInUse = false,
}) => SwapOffer(
  id: id,
  maker: mine ? mockSwapMaker : 'other_maker',
  escrowSats: 100000,
  terms: mockSwapTerms(btcSats: btcSats),
  mine: mine,
  state: state,
  l2Burials: l2Burials,
  dustWarning: btcSats < 330,
  addressInUse: addressInUse,
);
