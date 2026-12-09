import type { RouteComponentProps } from "wouter-preact";

export default function Hello({ params }: RouteComponentProps) {
  return (
    <>
      <h1>Hello {params.name}!</h1>
      <p>
        Matched from <code>web/src/routes/hello/[name].tsx</code>.
      </p>
    </>
  );
}
