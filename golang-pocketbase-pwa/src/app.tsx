import type { ComponentType } from "preact";
import { render } from "preact";
import type { RouteComponentProps } from "wouter-preact";
import { Link, Route, Switch } from "wouter-preact";
import { greetings } from "./db.ts";
import "./style.css";

// Every file under src/routes is a route:
//   src/routes/index.tsx        -> /
//   src/routes/about.tsx        -> /about
//   src/routes/hello/[name].tsx -> /hello/:name
const pages = import.meta.glob<{ default: ComponentType<RouteComponentProps> }>(
  "../app/**/*.{tsx,jsx}",
  { eager: true },
);

const routes = Object.entries(pages)
  .map(([filePath, module]) => {
    const path = filePath
      .replace(/^\.\.\/app/, "")
      .replace(/\.(tsx|jsx)$/, "")
      .replace(/\/index$/, "")
      .replace(/\[([^\]]+)\]/g, ":$1");

    return { path: path || "/", component: module.default };
  })
  // Static routes before dynamic ones, so Switch matches them first.
  .sort((a, b) => Number(a.path.includes(":")) - Number(b.path.includes(":")));

function App() {
  return (
    <>
      <nav>
        <Link href="/">Home</Link>
        <Link href="/about">About</Link>
        <Link href="/hello/world">Hello</Link>
      </nav>
      <main>
        <Switch>
          {routes.map(({ path, component }) => (
            <Route key={path} path={path} component={component} />
          ))}
          <Route>404: Page not found</Route>
        </Switch>
      </main>
    </>
  );
}

render(<App />, document.getElementById("app")!);

// Seed one document so the SignalDB wiring has something to show.
if (!greetings.findOne({ id: "hello" })) {
  void greetings.insert({ id: "hello", text: "Hello from SignalDB" });
}
