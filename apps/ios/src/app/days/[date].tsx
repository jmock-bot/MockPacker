import { dayLabel, eachDay } from '@mockpacker/core/format';
import { recommendOutfit } from '@mockpacker/core/packing';
import { Stack, useLocalSearchParams } from 'expo-router';
import { View } from 'react-native';
import { Card, Heading, Screen, Txt } from '@/components/ui';
import { useTrip } from '@/data/TripProvider';

export default function DayScreen() {
  const { date } = useLocalSearchParams<{ date: string }>();
  const { trip, activities, themes, outfits, weather, members } = useTrip();

  // The date comes from the URL, so check it before using it.
  if (!eachDay(trip.start_date, trip.end_date).includes(date))
    return (
      <Screen>
        <Card>
          <Heading>That date isn’t part of this trip</Heading>
          <Txt color="textMuted">Go back to pick a day from the list.</Txt>
        </Card>
      </Screen>
    );

  const today = activities.filter((a) => a.date === date);
  const chosen = outfits.filter((o) => o.date === date && o.chosen);
  const wear = recommendOutfit({
    day: date,
    weather: weather.find((w) => w.date === date),
    activities: today,
    theme: themes.find((t) => t.date === date),
    otherOutfits: outfits.filter((o) => o.member_id === members[0].id && o.date !== date),
  });

  return (
    <Screen>
      <Stack.Screen options={{ title: dayLabel(date) }} />
      <Card>
        <Heading>What to wear</Heading>
        <Txt bold>{wear.headline}</Txt>
        {wear.pieces.map((p) => <Txt key={p}>• {p}</Txt>)}
        {wear.notes.map((n) => <Txt key={n} size="caption" color="textMuted">{n}</Txt>)}
      </Card>
      <Card>
        <Heading>Plans</Heading>
        {today.length === 0 && <Txt color="textMuted">Free day, no plans yet</Txt>}
        {today.map((a) => (
          <View key={a.id}>
            <Txt>{a.name}</Txt>
            <Txt size="caption" color="textMuted">{[a.start_time, a.location, a.dress_code].filter(Boolean).join(' · ')}</Txt>
          </View>
        ))}
      </Card>
      {chosen.length > 0 && (
        <Card>
          <Heading>Outfits chosen</Heading>
          {chosen.map((o) => (
            <View key={o.id}>
              <Txt>{members.find((m) => m.id === o.member_id)?.name}: {o.title}</Txt>
              <Txt size="caption" color="textMuted">{[o.top_item, o.bottom_item, o.shoes].filter(Boolean).join(', ')}</Txt>
            </View>
          ))}
        </Card>
      )}
    </Screen>
  );
}
