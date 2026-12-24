import { shortDate } from '@mockpacker/core/format';
import { BAG_STATUS_LABELS, groupByCategory } from '@mockpacker/core/statuses';
import type { PackingItem } from '@mockpacker/core/types';
import * as Haptics from 'expo-haptics';
import { SymbolView } from 'expo-symbols';
import { useMemo, useState, type ReactNode } from 'react';
import { Pressable, ScrollView, StyleSheet, View } from 'react-native';
import { Card, FilterChip, Heading, ProgressBar, Screen, styles, Tag, Txt } from '@/components/ui';
import { useTrip } from '@/data/TripProvider';
import { TAP, useTheme } from '@/theme';

const isToBuy = (i: PackingItem) => i.status === 'need' || i.status === 'considering';

const STATUS_FILTERS: { label: string; test: (i: PackingItem) => boolean }[] = [
  { label: 'All', test: () => true },
  { label: 'To pack', test: (i) => !i.packed },
  { label: 'Packed', test: (i) => i.packed },
  { label: 'To buy', test: isToBuy },
];

export default function PackingScreen() {
  const { items, members, setItemPacked } = useTrip();
  const [status, setStatus] = useState(STATUS_FILTERS[0]);
  /** undefined = everyone, null = shared items (as in the database), otherwise a member id. */
  const [owner, setOwner] = useState<string | null | undefined>(undefined);

  const groups = useMemo(
    () => groupByCategory(items.filter((i) => status.test(i) && (owner === undefined || i.member_id === owner))),
    [items, status, owner]
  );
  const packed = items.filter((i) => i.packed).length;
  const owners = [
    { id: undefined, name: 'Everyone' },
    ...members.filter((m) => m.role !== 'viewer'),
    { id: null, name: 'Shared' },
  ];

  const toggle = (item: PackingItem) => {
    if (!item.packed) void Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    setItemPacked(item.id, !item.packed);
  };

  return (
    <Screen>
      <View style={{ gap: 8 }}>
        <Txt color="textMuted">{packed} of {items.length} packed</Txt>
        <ProgressBar value={(packed / items.length) * 100} label="Overall packing progress" />
      </View>

      <View style={{ gap: 8 }}>
        <FilterRow>
          {STATUS_FILTERS.map((f) => (
            <FilterChip key={f.label} label={f.label} selected={f === status} onPress={() => setStatus(f)} />
          ))}
        </FilterRow>
        <FilterRow>
          {owners.map((o) => (
            <FilterChip key={o.name} label={o.name} selected={o.id === owner} onPress={() => setOwner(o.id)} />
          ))}
        </FilterRow>
      </View>

      {groups.length === 0 && (
        <Card>
          <Heading>Nothing matches these filters</Heading>
          <Txt color="textMuted">Try a different traveler or status.</Txt>
        </Card>
      )}

      {groups.map(({ category, items: inCategory }) => (
        <Card key={category} flush>
          <View style={[styles.spread, local.header]}>
            <Heading>{category}</Heading>
            <Txt size="caption" color="textMuted">{inCategory.filter((i) => i.packed).length} of {inCategory.length}</Txt>
          </View>
          {inCategory.map((item) => (
            <ItemRow
              key={item.id}
              item={item}
              owner={members.find((m) => m.id === item.member_id)?.name ?? 'Shared'}
              onToggle={() => toggle(item)}
            />
          ))}
        </Card>
      ))}
    </Screen>
  );
}

const FilterRow = ({ children }: { children: ReactNode }) => (
  <ScrollView horizontal showsHorizontalScrollIndicator={false} style={local.filters} contentContainerStyle={local.filterContent}>
    {children}
  </ScrollView>
);

function ItemRow({ item, owner, onToggle }: { item: PackingItem; owner: string; onToggle: () => void }) {
  const theme = useTheme();
  const tags = [
    owner,
    item.status !== 'own' && BAG_STATUS_LABELS[item.status],
    !item.required && 'Optional',
    item.last_minute && 'Last minute',
    item.day && shortDate(item.day).replace(/, \d{4}$/, ''),
  ].filter((t) => typeof t === 'string');

  return (
    <Pressable
      accessibilityRole="checkbox"
      accessibilityState={{ checked: item.packed }}
      accessibilityLabel={[item.name, item.qty > 1 && `quantity ${item.qty}`, ...tags, item.notes].filter(Boolean).join(', ')}
      onPress={onToggle}
      style={({ pressed }) => [local.item, { borderTopColor: theme.border }, pressed && { backgroundColor: theme.surfaceAlt }]}
    >
      <SymbolView name={item.packed ? 'checkmark.circle.fill' : 'circle'} size={26} tintColor={theme.accent} />
      <View style={[styles.grow, { gap: 4 }]}>
        <Txt color={item.packed ? 'textMuted' : 'text'} style={item.packed && local.done}>
          {item.name}{item.qty > 1 ? ` ×${item.qty}` : ''}
        </Txt>
        <View style={styles.wrap}>
          {tags.map((t) => <Tag key={t} color={t === BAG_STATUS_LABELS.need ? 'danger' : 'textMuted'}>{t}</Tag>)}
        </View>
        {item.notes && <Txt size="caption" color="textMuted">{item.notes}</Txt>}
      </View>
    </Pressable>
  );
}

const local = StyleSheet.create({
  header: { paddingHorizontal: 16, paddingVertical: 12 },
  // Rows run to the screen edge so cut-off chips show there is more to scroll.
  filters: { marginHorizontal: -16 },
  filterContent: { paddingHorizontal: 16, gap: 8 },
  item: {
    flexDirection: 'row', alignItems: 'flex-start', gap: 12, minHeight: TAP, paddingHorizontal: 16, paddingVertical: 10,
    borderTopWidth: StyleSheet.hairlineWidth,
  },
  done: { textDecorationLine: 'line-through' },
});
