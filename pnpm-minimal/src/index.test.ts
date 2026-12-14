import { describe, expect, it } from "vitest";

import { VERSION, greet } from "./index.js";

describe("greet", () => {
  it("greets the world by default", () => {
    expect(greet()).toBe("hello, world");
  });

  it("greets a named person", () => {
    expect(greet("nathan")).toBe("hello, nathan");
  });

  it("exports a version", () => {
    expect(VERSION).toMatch(/^\d+\.\d+\.\d+$/);
  });
});
