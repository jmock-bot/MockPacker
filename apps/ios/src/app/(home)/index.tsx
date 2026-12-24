import { daysUntil, percent, shortDate } from '@mockpacker/core/format';
import { computeReadiness } from '@mockpacker/core/readiness';
import { SymbolView } from 'expo-symbols';
import { useMemo } from 'react';
import { View } from 'react-native';
import { Card, Heading, ProgressBar, Screen, styles, Txt } from '@/components/ui';
import { useTrip } from '@/data/TripProvider';
import { useTheme } from '@/theme';

const PARTS = [
  ['packing', 'Packing'],
  ['shopping', 'Shopping'],
  ['shipping', 'Shipping'],
  ['documents', 'Documents'],
  ['outfits', 'Outfits'],
  ['activityPrep', 'Activities'],
] as const;

export default function HomeScreen() {
  const theme = useTheme();
  const { trip, items, shipments, outfits, themes, activities, members } = useTrip();
  const { overall, breakdown, alerts, perTraveler } = useMemo(
    () => computeReadiness({ trip, items, shipments, outfits, themes, activities, members }),
    [trip, items, shipments, outfits, themes, activities, members]
  );
  const countdown = daysUntil(trip.start_date) ?? 0;
  const tone = overall >= 80 ? 'success' : overall >= 50 ? 'warning' : 'danger';

  return (
    <Screen>
      <View>
        <Txt size="label" color="textMuted">{trip.name} · {trip.city}</Txt>
        {countdown > 0 ? (
          <Txt accessibilityLabel={`${countdown} day${countdown === 1 ? '' : 's'} to go`}>
            <Txt size="display">{countdown}</Txt>
            <Txt size="label" color="textMuted">{countdown === 1 ? ' day to go' : ' days to go'}</Txt>
          </Txt>
        ) : (
          <Txt size="display">{countdown === 0 ? 'Today' : 'Underway'}</Txt>
        )}
        <Txt color="textMuted">{shortDate(trip.start_date)} – {shortDate(trip.end_date)}</Txt>
      </View>

      <Card>
        <View style={styles.spread}>
          <Heading>Trip readiness</Heading>
          <Txt bold color={tone}>{percent(overall)}</Txt>
        </View>
        <ProgressBar value={overall} label="Trip readiness" color={tone} />
        {PARTS.map(([key, label]) => (
          <View key={key} style={{ gap: 4 }}>
            <View style={styles.spread} accessibilityElementsHidden>
              <Txt size="caption" color="textMuted">{label}</Txt>
              <Txt size="caption" color="textMuted">{percent(breakdown[key])}</Txt>
            </View>
            <ProgressBar value={breakdown[key]} label={label} />
          </View>
        ))}
      </Card>

      {alerts.length > 0 && (
        <Card>
          <Heading>Needs attention</Heading>
          {alerts.map((a) => (
            <View key={a.text} style={styles.row}>
              <SymbolView name="exclamationmark.triangle.fill" size={20} tintColor={a.tone === 'rose' ? theme.danger : theme.warning} />
              <Txt style={styles.grow}>{a.text}</Txt>
            </View>
          ))}
        </Card>
      )}

      <Card>
        <Heading>Who’s packed?</Heading>
        {perTraveler.map(({ member, packed, total, pct }) => (
          <View key={member.id} style={{ gap: 4 }}>
            <View style={styles.spread}>
              <Txt size="label">{member.name}</Txt>
              <Txt size="caption" color="textMuted">{packed} of {total}</Txt>
            </View>
            <ProgressBar value={pct} label={`${member.name} packing progress`} />
          </View>
        ))}
      </Card>

      <Txt size="caption" color="textMuted">Sample trip. Changes reset when you close the app.</Txt>
    </Screen>
  );
}
