import { greetingCursor, useLiveQuery } from "../src/db.ts";

export default function Home() {
  const greetings = useLiveQuery(greetingCursor);

  return (
    <>
      <h1>Hello World</h1>
      {greetings.map((greeting) => (
        <p key={greeting.id}>{greeting.text}</p>
      ))}
      <p>
        Go + Vite + Preact + PWA + SignalDB + file-based routing, wired to the
        bare minimum.
      </p>
      <p>
        Try <a href="/hello/you">/hello/you</a>.
      </p>
    </>
  );
}
