import "@testing-library/jest-dom";
import { vi } from "vitest";

// jsdom doesn't implement ResizeObserver / IntersectionObserver, but several
// Radix primitives (Slider, Select, Popover, …) measure their trigger/host
// size via @radix-ui/react-use-size. Provide a no-op stub so they render in
// tests without throwing.
class ResizeObserverStub {
  observe() {}
  unobserve() {}
  disconnect() {}
}
class IntersectionObserverStub {
  observe() {}
  unobserve() {}
  disconnect() {}
  takeRecords() {
    return [];
  }
  root = null;
  rootMargin = "";
  thresholds = [];
}
vi.stubGlobal("ResizeObserver", ResizeObserverStub);
vi.stubGlobal("IntersectionObserver", IntersectionObserverStub);

// jsdom doesn't implement Element.scrollIntoView; cmdk (Command) and some
// Radix primitives call it when managing focus/selection.
if (!Element.prototype.scrollIntoView) {
  Element.prototype.scrollIntoView = (() => {}) as Element["scrollIntoView"];
}
