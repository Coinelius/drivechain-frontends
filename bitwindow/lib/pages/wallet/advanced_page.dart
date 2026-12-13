import 'package:auto_route/auto_route.dart';
import 'package:bitwindow/main.dart';
import 'package:bitwindow/pages/wallet/bitdrive_page.dart';
import 'package:bitwindow/pages/wallet/denability_page.dart';
import 'package:bitwindow/pages/wallet/wallet_consolidate.dart';
import 'package:bitwindow/pages/wallet/wallet_multisig_lounge.dart';
import 'package:bitwindow/providers/transactions_provider.dart';
import 'package:bitwindow/routing/router.dart';
import 'package:bitwindow/widgets/no_wallet_card.dart';
import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';
import 'package:sail_ui/sail_ui.dart';

/// The Advanced tab: Deniability, Consolidate, Multisig Lounge and BitDrive.
@RoutePage()
class AdvancedPage extends StatelessWidget {
  const AdvancedPage({super.key});

  static const String deniabilitySubtabLabel = 'Deniability';
  static const String consolidateSubtabLabel = 'Consolidate';
  static const String multisigLoungeSubtabLabel = 'Multisig Lounge';
  static const String bitDriveSubtabLabel = 'BitDrive';

  static final GlobalKey<InlineTabBarState> tabKey = GlobalKey<InlineTabBarState>();

  /// The tab a caller asked for before the page mounted. The next build opens it.
  static String? _pendingSubtab;

  @visibleForTesting
  static String? get pendingSubtab => _pendingSubtab;

  /// Opens a tab by label, or on the next build if the page is not mounted.
  static void openSubtab(String label) {
    final state = tabKey.currentState;
    if (state == null) {
      _pendingSubtab = label;
      return;
    }
    final index = state.widget.tabs.indexWhere((tab) => tab.label == label);
    if (index < 0) {
      return;
    }
    state.setIndex(index, null);
  }

  /// Shows the Advanced tab and opens [label] on it.
  static void open(String label) {
    GetIt.I.get<AppRouter>().navigate(const AdvancedRoute());
    openSubtab(label);
  }

  @override
  Widget build(BuildContext context) {
    if (_pendingSubtab case final label?) {
      _pendingSubtab = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => openSubtab(label));
    }
    void fetchTransactions() => GetIt.I.get<TransactionProvider>().fetch();
    return QtPage(
      child: InlineTabBar(
        key: tabKey,
        tabs: [
          SingleTabItem(
            label: deniabilitySubtabLabel,
            child: NoWalletGate(child: DeniabilityTab(newWindowButton: SubWindowTypes.deniability)),
            onTap: fetchTransactions,
          ),
          SingleTabItem(
            label: consolidateSubtabLabel,
            child: const NoWalletGate(child: ConsolidateTab()),
            onTap: fetchTransactions,
          ),
          SingleTabItem(
            label: multisigLoungeSubtabLabel,
            child: NoWalletGate(child: MultisigLoungeTab()),
          ),
          SingleTabItem(
            label: bitDriveSubtabLabel,
            child: NoWalletGate(child: BitDriveTab()),
          ),
        ],
      ),
    );
  }
}
