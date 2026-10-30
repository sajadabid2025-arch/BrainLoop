import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/catalog.dart';
import '../../core/localization/strings.dart';
import '../../core/design/brain_style.dart';
import '../../core/state.dart';
import '../../shared/components.dart';

class ShopPage extends ConsumerStatefulWidget {
  const ShopPage({super.key, this.inventoryOnly = false});
  final bool inventoryOnly;
  @override
  ConsumerState<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends ConsumerState<ShopPage> {
  String category = 'character';
  String filter = 'All';
  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletStateProvider);
    final lang = ref.watch(appProvider.select((state) => state.language));
    final ownedItems = ref.watch(inventoryStateProvider);
    final inventory = {
      for (final row in ownedItems) row['item_id'] as String: row,
    };
    final kinds = ['character', 'avatar', 'theme', 'effect', 'frame', 'badge'];
    final list = cosmetics
        .where(
          (e) =>
              e.kind == category &&
              (!widget.inventoryOnly || inventory.containsKey(e.id)),
        )
        .where((e) {
          final row = inventory[e.id];
          if (filter == 'Owned') return row != null;
          if (filter == 'Locked') return row == null;
          if (filter == 'Favorites') return row?['favorite'] == 1;
          if (filter == 'Equipped') return row?['equipped'] == 1;
          if (filter == 'New')
            return row != null &&
                (DateTime.tryParse(row['acquired_at'] as String? ?? '')
                        ?.isAfter(
                          DateTime.now().subtract(const Duration(days: 7)),
                        ) ??
                    false);
          return true;
        })
        .toList();
    return PageFrame(
      children: [
        Text(
          widget.inventoryOnly ? tr(lang, 'shop.collection') : tr(lang, 'shop.hero'),
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(
          widget.inventoryOnly
              ? tr(lang, 'shop.collection_subtitle')
              : tr(lang, 'shop.subtitle'),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            CurrencyChip(
              value: (wallet['coins'] as num?)?.toInt() ?? 0,
              diamond: false,
            ),
            const SizedBox(width: 8),
            CurrencyChip(
              value: (wallet['diamonds'] as num?)?.toInt() ?? 0,
              diamond: true,
            ),
          ],
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kinds.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) => ChoiceChip(
              label: Text(
                tr(lang, 'shop.category.${kinds[i]}'),
              ),
              selected: category == kinds[i],
              onSelected: (_) => setState(() => category = kinds[i]),
            ),
          ),
        ),
        if (widget.inventoryOnly) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final value in [
                'All',
                'Owned',
                'Locked',
                'Favorites',
                'New',
                'Equipped',
              ])
                ChoiceChip(
                  label: Text(value),
                  selected: filter == value,
                  onSelected: (_) => setState(() => filter = value),
                ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        if (list.isEmpty)
          EmptyState(
            icon: Icons.inventory_2_outlined,
            title: tr(lang, 'shop.empty'),
            message: tr(lang, 'shop.empty_hint'),
          ),
        LayoutBuilder(builder: (context, bounds) => GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: list.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: bounds.maxWidth >= 1020 ? 4
                : bounds.maxWidth >= 700 ? 3
                : bounds.maxWidth >= 310 ? 2 : 1,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 230,
          ),
          itemBuilder: (context, i) => _item(list[i], inventory[list[i].id]),
        )),
        if (!widget.inventoryOnly) ...[
          SectionHeading(tr(lang, 'shop.coming')),
          BrainCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.diamond_outlined),
              title: Text(tr(lang, 'shop.premium')),
              subtitle: Text(
                tr(lang, 'shop.premium_offline'),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _item(Cosmetic item, Map<String, dynamic>? inventoryRow) {
    final owned = inventoryRow != null;
    final equipped = inventoryRow?['equipped'] == 1;
    final lang = ref.read(appProvider).language;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BrainStyle.r24,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant
          .withValues(alpha: .18)),
        boxShadow: BrainStyle.shadow(context),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(color: Colors.transparent, child: InkWell(
        borderRadius: BrainStyle.r24,
        onTap: () => _details(item),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CollectibleArtwork(item: item, height: 120, portraitSize: 88),
            const SizedBox(height: 8),
            Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: Text(
                equipped ? tr(lang, 'equipped')
                  : owned ? tr(lang, 'owned')
                  : tr(lang, 'shop.price', {
                      'price': '${item.price}', 'currency': item.currency}),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: owned ? const Color(0xFF299A65)
                  : BrainStyle.mutedText(context), fontSize: 11.5),
              )),
              const SizedBox(width: 4),
              Text(owned ? tr(lang, 'shop.preview') : tr(lang, 'shop.view'),
                style: const TextStyle(color: BrainStyle.violet,
                  fontSize: 12, fontWeight: FontWeight.w700)),
              const Icon(Icons.chevron_right_rounded,
                size: 15, color: BrainStyle.violet),
            ]),
          ]),
        ),
      )),
    );
  }

  void _details(Cosmetic item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => Consumer(
        builder: (context, ref, _) {
          ref.watch(inventoryStateProvider);
          final state = ref.read(appProvider);
          final owned = state.owns(item.id);
          final equipped = state.owned.any(
            (e) => e['item_id'] == item.id && e['equipped'] == 1,
          );
          return SafeArea(
            child: SingleChildScrollView(child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: CollectibleArtwork(item: item,
                      height: 230, portraitSize: 180)),
                  const SizedBox(height: 16),
                  Text(
                    item.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  Text(tr(state.language, 'shop.rarity', {'kind': item.kind, 'rarity': item.rarity})),
                  const SizedBox(height: 8),
                  Text(item.personality),
                  const SizedBox(height: 20),
                  if (owned)
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: equipped
                                ? null
                                : () async {
                                    try {
                                      await ref
                                          .read(appProvider.notifier)
                                          .equipItem(item);
                                      if (context.mounted)
                                        Navigator.pop(context);
                                    } catch (error) {
                                      if (context.mounted)
                                        showFriendlyError(context, error);
                                    }
                                  },
                            child: Text(equipped ? tr(state.language, 'equipped') : tr(state.language, 'equip')),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Favorite',
                          onPressed: () =>
                              ref.read(appProvider.notifier).favorite(item.id),
                          icon: Icon(
                            state.favorite(item.id)
                                ? Icons.favorite
                                : Icons.favorite_border,
                          ),
                        ),
                      ],
                    )
                  else if (item.price > 0 && item.currency != 'achievement')
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () async {
                          try {
                            await ref
                                .read(appProvider.notifier)
                                .purchaseItem(item);
                            if (context.mounted) Navigator.pop(context);
                          } catch (error) {
                            if (context.mounted)
                              showFriendlyError(context, error);
                          }
                        },
                        child: Text(tr(state.language, 'shop.unlock', {'price': '${item.price}', 'currency': item.currency})),
                      ),
                    )
                  else
                    const Text('Unlock through achievements or events.'),
                ],
              ),
            )),
          );
        },
      ),
    );
  }
}
