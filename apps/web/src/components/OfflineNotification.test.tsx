import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen } from "@testing-library/react";
import { OfflineNotification } from "./OfflineNotification";

vi.mock("@/hooks/useOnlineStatus", () => ({
  useOnlineStatus: vi.fn(),
}));

import { useOnlineStatus } from "@/hooks/useOnlineStatus";

const mockedUseOnlineStatus = vi.mocked(useOnlineStatus);

describe("OfflineNotification", () => {
  beforeEach(() => {
    mockedUseOnlineStatus.mockReset();
  });

  it("returns null when online", () => {
    mockedUseOnlineStatus.mockReturnValue(true);
    const { container } = render(<OfflineNotification />);
    expect(container.firstChild).toBeNull();
  });

  it("renders the offline banner when offline", () => {
    mockedUseOnlineStatus.mockReturnValue(false);
    render(<OfflineNotification />);
    expect(screen.getByText("Connection lost")).toBeInTheDocument();
    expect(
      screen.getByText("Changes may not be saved until connection is restored.")
    ).toBeInTheDocument();
  });
});
