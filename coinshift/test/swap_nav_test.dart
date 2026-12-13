import 'package:auto_route/auto_route.dart';
import 'package:coinshift/pages/tabs/buy_ecx_page.dart';
import 'package:coinshift/routing/router.dart';
import 'package:coinshift/widgets/swap/swap_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:sail_ui/shell/shell.dart';
import 'package:sidechain_core/mocks/mocks.dart';

import 'swap_fixture.dart';

/// Records the tabs it opens.
class _Nav implements ChainNavigator {
  final tabs = <String>[];

  @override
  Future<void> openTab(PageRouteInfo tab) async => tabs.add(tab.routeName);

  @override
  Future<void> push(PageRouteInfo route) async => throw UnimplementedError();

  @override
  Future<void> pop() async => throw UnimplementedError();
}

void main() {
  late MockCoinShiftRPC rpc;
  late _Nav nav;
  late CoinShiftSwapNav swapNav;

  setUp(() async {
    rpc = await setUpSwaps();
    nav = _Nav();
    GetIt.I.registerSingleton<ChainNavigator>(nav);
    swapNav = GetIt.I.get<CoinShiftSwapNav>();
  });

  test('openSell and openBuy open their tabs', () async {
    await swapNav.openSell();
    await swapNav.openBuy();
    expect(nav.tabs, [SellEcxRoute.name, BuyEcxRoute.name]);
  });

  test('selectReservation opens Buy ECX with the Pay panel of the reservation', () async {
    final id = swapId(9);
    rpc.swapReservations = [mockSwapReservation(id)];
    rpc.swapHistory = [mockSwapHistoryEntry(id)];
    final model = GetIt.I.get<BuyEcxViewModel>();
    await model.refresh();

    await swapNav.selectReservation(id);
    expect(nav.tabs, [BuyEcxRoute.name]);
    expect(model.selectedId, id);
    expect(model.selected?.id, id);
    expect(rpc.swapCalls.where((c) => c.$1 == 'swap_payment_instructions').last.$2.first, id);
    expect(model.instructions?.id, id);
  });
}
