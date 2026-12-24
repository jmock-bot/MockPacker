import type { ReactNode } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View, type TextProps } from 'react-native';
import { radius, TAP, type, useTheme, type Color } from '@/theme';

export function Txt({ size = 'body', color = 'text', bold, style, ...rest }: TextProps & { size?: keyof typeof type; color?: Color; bold?: boolean }) {
  const theme = useTheme();
  return <Text {...rest} style={[type[size], { color: theme[color] }, bold && styles.bold, style]} />;
}

/** Scrolling page. The ScrollView must stay the outermost view so that large
 *  titles collapse and tapping the active tab scrolls to the top. */
export function Screen({ children }: { children: ReactNode }) {
  const theme = useTheme();
  return (
    <ScrollView
      contentInsetAdjustmentBehavior="automatic"
      style={{ backgroundColor: theme.canvas }}
      contentContainerStyle={styles.screen}
    >
      {children}
    </ScrollView>
  );
}

export function Card({ children, flush }: { children: ReactNode; flush?: boolean }) {
  const theme = useTheme();
  return (
    <View style={[styles.card, { backgroundColor: theme.surface, borderColor: theme.border }, flush && styles.flush]}>
      {children}
    </View>
  );
}

export const Heading = ({ children }: { children: ReactNode }) => (
  <Txt bold accessibilityRole="header">{children}</Txt>
);

export function ProgressBar({ value, label, color = 'text' }: { value: number; label: string; color?: Color }) {
  const theme = useTheme();
  const now = Math.max(0, Math.min(100, Math.round(value)));
  return (
    <View
      accessible
      accessibilityRole="progressbar"
      accessibilityLabel={label}
      accessibilityValue={{ min: 0, max: 100, now, text: `${now}%` }}
      style={[styles.track, { backgroundColor: theme.border }]}
    >
      <View style={[styles.fill, { width: `${now}%`, backgroundColor: theme[color] }]} />
    </View>
  );
}

/** Small non-interactive label. */
export function Tag({ children, color = 'textMuted' }: { children: ReactNode; color?: Color }) {
  const theme = useTheme();
  return (
    <View style={[styles.tag, { backgroundColor: theme.surfaceAlt }]}>
      <Txt size="caption" color={color}>{children}</Txt>
    </View>
  );
}

/** One choice in a filter row. */
export function FilterChip({ label, selected, onPress }: { label: string; selected: boolean; onPress: () => void }) {
  const theme = useTheme();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ selected }}
      onPress={onPress}
      style={({ pressed }) => [
        styles.filter,
        { backgroundColor: selected ? theme.accent : theme.surface, borderColor: selected ? theme.accent : theme.border },
        pressed && styles.pressed,
      ]}
    >
      <Txt size="label" color={selected ? 'onAccent' : 'accent'}>{label}</Txt>
    </Pressable>
  );
}

export const styles = StyleSheet.create({
  bold: { fontWeight: '700' },
  screen: { padding: 16, gap: 16 },
  card: { borderRadius: radius.card, borderCurve: 'continuous', borderWidth: StyleSheet.hairlineWidth, padding: 16, gap: 12 },
  flush: { padding: 0, gap: 0, overflow: 'hidden' },
  track: { height: 8, borderRadius: 4, overflow: 'hidden' },
  fill: { height: '100%', borderRadius: 4 },
  tag: { borderRadius: radius.chip, paddingHorizontal: 8, paddingVertical: 3 },
  filter: { minHeight: TAP, justifyContent: 'center', paddingHorizontal: 14, borderRadius: TAP / 2, borderWidth: 1 },
  pressed: { opacity: 0.6 },
  row: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  wrap: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', gap: 6 },
  spread: { flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between', columnGap: 8 },
  grow: { flex: 1 },
});
