export default function Post({ id }: any) {
  return (
    <main>
      <h1>Post: {id}</h1>
      <p>Route params come from the Go router.</p>
    </main>
  );
}
