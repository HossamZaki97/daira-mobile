import 'package:material_ui/material_ui.dart';

import '../../core/models/app_settings.dart';
import '../../design/design.dart';
import '../../l10n/messages.dart';

/// Picks a circle's currency: search on top, «Suggested» (the person's country, last used and the
/// popular ones), then every other currency A–Z. Tall sheet with its own list, so every row scrolls
/// into view. Returns the chosen code, or null.
Future<String?> showCurrencyPicker(
  BuildContext context, {
  required List<Currency> currencies,
  required String selected,
  List<String> suggested = const [],
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  constraints: const BoxConstraints(maxWidth: Sizes.maxContent),
  builder: (_) => CurrencyPicker(currencies: currencies, selected: selected, suggested: suggested),
);

class CurrencyPicker extends StatefulWidget {
  const CurrencyPicker({required this.currencies, required this.selected, this.suggested = const [], super.key});
  final List<Currency> currencies;
  final String selected;

  /// Codes shown first, in this order, before the popular ones.
  final List<String> suggested;

  @override
  State<CurrencyPicker> createState() => _CurrencyPickerState();
}

class _CurrencyPickerState extends State<CurrencyPicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// (suggested, others) for the current search.
  (List<Currency>, List<Currency>) get _groups {
    final query = _search.text;
    final byCode = {for (final c in widget.currencies) c.code: c};
    final top = <Currency>[
      for (final code in {widget.selected, ...widget.suggested})
        if (byCode[code] case final c?) c,
      for (final c in widget.currencies)
        if (c.popular && c.code != widget.selected && !widget.suggested.contains(c.code)) c,
    ];
    final topCodes = {for (final c in top) c.code};
    final rest = [for (final c in widget.currencies) if (!topCodes.contains(c.code)) c]
      ..sort((a, b) => (a.name.isEmpty ? a.code : a.name).compareTo(b.name.isEmpty ? b.code : b.name));
    return ([for (final c in top) if (c.matches(query)) c], [for (final c in rest) if (c.matches(query)) c]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final colors = context.colors;
    final (top, rest) = _groups;
    final height = MediaQuery.sizeOf(context).height * 0.85;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t.currency, style: context.text.titleLarge),
                  const SizedBox(height: Space.xs),
                  Text(t.currencyRare, style: context.text.bodyMedium?.copyWith(color: colors.textMuted)),
                  const SizedBox(height: Space.md),
                  AppTextField(
                    label: t.currencySearch,
                    controller: _search,
                    icon: AppIcons.search,
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: Space.xs),
                ],
              ),
            ),
            Expanded(
              child: top.isEmpty && rest.isEmpty
                  ? Center(child: Text(t.currencyNone, style: context.text.bodyMedium?.copyWith(color: colors.textMuted)))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, Space.xl),
                      children: [
                        if (top.isNotEmpty) ...[
                          _Header(t.currencySuggested),
                          for (final c in top) _Row(currency: c, selected: c.code == widget.selected),
                        ],
                        if (rest.isNotEmpty) ...[
                          _Header(t.currencyAll),
                          for (final c in rest) _Row(currency: c, selected: c.code == widget.selected),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(top: Space.md, bottom: Space.xs, start: Space.xs),
    child: Text(label, style: context.text.labelLarge?.copyWith(color: context.colors.textMuted)),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.currency, required this.selected});
  final Currency currency;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final c = currency;
    return Material(
      color: selected ? colors.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(Radii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: () => Navigator.pop(context, c.code),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.sm),
          child: Row(
            children: [
              // The code in a small badge, always left to right («PKR»).
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(color: colors.surfaceSunken, borderRadius: BorderRadius.circular(Radii.sm)),
                child: Text(
                  c.code,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: context.text.labelLarge?.copyWith(color: colors.text),
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Text(c.name.isEmpty ? c.code : c.name, style: context.text.bodyLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (c.symbol.isNotEmpty && c.symbol != c.code)
                Text(c.symbol, textDirection: TextDirection.ltr, style: context.text.bodyMedium?.copyWith(color: colors.textMuted)),
              if (selected) ...[const SizedBox(width: Space.sm), Icon(AppIcons.check, size: 20, color: colors.primary)],
            ],
          ),
        ),
      ),
    );
  }
}
