import { dayLabel, eachDay } from '@mockpacker/core/format';
import { Link } from 'expo-router';
import { SymbolView } from 'expo-symbols';
import { Pressable, View } from 'react-native';
import { Card, Screen, styles, Txt } from '@/components/ui';
import { useTrip } from '@/data/TripProvider';
import { useTheme } from '@/theme';

export default function DaysScreen() {
  const theme = useTheme();
  const { trip, activities, themes, weather } = useTrip();

  return (
    <Screen>
      {eachDay(trip.start_date, trip.end_date).map((date) => {
        const w = weather.find((x) => x.date === date);
        const dayTheme = themes.find((t) => t.date === date);
        return (
          <Link key={date} href={{ pathname: '/days/[date]', params: { date } }} asChild>
            <Pressable accessibilityRole="button" style={({ pressed }) => pressed && styles.pressed}>
              <Card>
                <View style={styles.row}>
                  <View style={[styles.grow, { gap: 4 }]}>
                    <Txt bold>{dayLabel(date)}</Txt>
                    {dayTheme && <Txt size="label">Theme: {dayTheme.name}</Txt>}
                    {activities.filter((a) => a.date === date).map((a) => (
                      <Txt key={a.id} color="textMuted">{a.start_time} · {a.name}</Txt>
                    ))}
                    {w?.tMin != null && w.tMax != null && (
                      <Txt size="caption" color="textMuted">{w.tMin}–{w.tMax}°F · {w.precipProb ?? 0}% rain</Txt>
                    )}
                  </View>
                  <SymbolView name="chevron.right" size={16} tintColor={theme.accent} />
                </View>
              </Card>
            </Pressable>
          </Link>
        );
      })}
      <Txt size="caption" color="textMuted">Sample weather, not a live forecast.</Txt>
    </Screen>
  );
}
