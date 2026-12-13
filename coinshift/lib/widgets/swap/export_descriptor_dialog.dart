import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sail_ui/sail_ui.dart';

/// The Bitcoin Core commands that import [export] into wallet `coinshift-offer-<i>` and send its BTC.
String swapCoreSequence(SwapDescriptorExport export, {required bool reveal}) {
  final wallet = 'coinshift-offer-${export.accountIndex}';
  final import = reveal ? export.coreImport : '<core_import: press Show>';
  return [
    'bitcoin-cli createwallet $wallet false true',
    "bitcoin-cli -rpcwallet=$wallet importdescriptors '$import'",
    'bitcoin-cli -rpcwallet=$wallet getbalances',
    "bitcoin-cli -rpcwallet=$wallet sendall '[\"<your address>\"]'",
  ].join('\n');
}

/// Shows the descriptor of one offer account; [onSweep] (regtest) sweeps it into the BTC guest wallet.
Future<void> showExportDescriptorDialog(
  BuildContext context,
  SwapDescriptorExport export, {
  Future<String> Function()? onSweep,
}) => widgetDialog<void>(
  context: context,
  title: 'Export descriptor',
  subtitle: 'Offer account ${export.accountIndex} (${export.network})',
  maxWidth: 760,
  child: ExportDescriptorBody(export: export, onSweep: onSweep),
);

class ExportDescriptorBody extends StatefulWidget {
  final SwapDescriptorExport export;
  final Future<String> Function()? onSweep;

  const ExportDescriptorBody({super.key, required this.export, this.onSweep});

  @override
  State<ExportDescriptorBody> createState() => _ExportDescriptorBodyState();
}

class _ExportDescriptorBodyState extends State<ExportDescriptorBody> {
  bool _shown = false;
  String? _sweep;

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showSnackBar(context, 'Copied $what');
  }

  Future<void> _runSweep() async {
    try {
      final txid = await widget.onSweep!();
      setState(() => _sweep = 'Swept into the BTC guest wallet: $txid');
    } catch (e) {
      setState(() => _sweep = 'Sweep failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.export;
    final theme = SailTheme.of(context);
    final sequence = swapCoreSequence(e, reveal: _shown);
    return SailColumn(
      spacing: SailStyleValues.padding12,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (e.warning.isNotEmpty) SailText.secondary13(e.warning, color: theme.colors.error),
        SailDetailGroup(
          children: [
            SailDetailLine(
              label: 'Descriptor',
              value: _shown ? e.descriptor : '•' * 24,
              monospace: true,
              wrap: true,
              trailing: SailRow(
                spacing: SailStyleValues.padding08,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SailButton(
                    label: _shown ? 'Hide' : 'Show',
                    small: true,
                    variant: ButtonVariant.outline,
                    onPressed: () async => setState(() => _shown = !_shown),
                  ),
                  SailButton(
                    label: 'Copy',
                    small: true,
                    variant: ButtonVariant.outline,
                    onPressed: () => _copy(e.descriptor, 'the descriptor'),
                  ),
                ],
              ),
            ),
            SailDetailLine(label: 'Range', value: '[${e.rangeStart}, ${e.rangeEnd}]', monospace: true),
            SailDetailLine(label: 'Timestamp', value: '${e.timestamp}', monospace: true),
            for (final a in e.addresses)
              SailDetailLine(
                label: 'Child ${a.child}',
                value: '${a.address}  ${a.paidSats == null ? 'unpaid' : 'paid ${a.paidSats} sats'}',
                monospace: true,
                copyable: true,
              ),
          ],
        ),
        SailText.primary13('Bitcoin Core', bold: true),
        SailText.secondary13(sequence, monospace: true),
        Align(
          alignment: Alignment.centerLeft,
          child: SailButton(
            label: 'Copy Core commands',
            small: true,
            variant: ButtonVariant.outline,
            onPressed: () => _copy(swapCoreSequence(e, reveal: true), 'the Core commands'),
          ),
        ),
        SailText.secondary13(
          'Sparrow: import the descriptor as an output descriptor, then set the gap limit to at least '
          '${e.rangeEnd + 1}, or later payments may be missed.',
        ),
        if (widget.onSweep != null)
          Align(
            alignment: Alignment.centerLeft,
            child: SailButton(label: 'Sweep into BTC guest wallet', onPressed: _runSweep),
          ),
        if (_sweep != null) SailText.secondary13(_sweep!),
      ],
    );
  }
}
