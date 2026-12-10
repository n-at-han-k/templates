export default function Layout({ children, _head }: any) {
  return (
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width,initial-scale=1" />
        <meta name="theme-color" content="#111111" />
        <link rel="icon" href="/static/icon.svg" type="image/svg+xml" />
        <title>{_head?.title || "Dark Native"}</title>
      </head>
      <body>
        <nav>
          <a href="/">Home</a>{" | "}
          <a href="/about">About</a>{" | "}
          <a href="/posts/hello">A post</a>{" | "}
          <a href="/native/">Expo app</a>
        </nav>
        {children}
      </body>
    </html>
  );
}
