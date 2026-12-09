import type { Cursor } from "@signaldb/core";
import { Collection } from "@signaldb/core";
import preactReactivity from "@signaldb/preact";
import { effect } from "@preact/signals-core";
import { useEffect, useState } from "preact/hooks";

export type Greeting = { id: string; text: string };

// The client-side reactive store. The Preact adapter connects SignalDB's
// queries to @preact/signals-core, so a query re-runs when data changes.
export const greetings = new Collection<Greeting>({
  name: "greetings",
  reactivity: preactReactivity,
});

export const greetingCursor = greetings.find({});

export function useLiveQuery<T extends { id: string }>(cursor: Cursor<T>): T[] {
  const [items, setItems] = useState<T[]>(() => cursor.fetch());

  useEffect(() => effect(() => setItems(cursor.fetch())), [cursor]);

  return items;
}
