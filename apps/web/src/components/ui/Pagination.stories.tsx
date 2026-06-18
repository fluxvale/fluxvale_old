import type { Meta, StoryObj } from "@storybook/react-vite";
import { useState } from "react";
import { Pagination } from "./Pagination";

const meta = {
  title: "Components/Pagination",
  component: Pagination,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Pagination>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: { currentPage: 1, totalPages: 5, onPageChange: () => {} },
  render: () => {
    const [page, setPage] = useState(1);
    return <Pagination currentPage={page} totalPages={5} onPageChange={setPage} />;
  },
};

export const ManyPages: Story = {
  args: { currentPage: 42, totalPages: 120, onPageChange: () => {} },
  render: () => {
    const [page, setPage] = useState(42);
    return <Pagination currentPage={page} totalPages={120} onPageChange={setPage} />;
  },
};

export const AtStart: Story = {
  args: { currentPage: 1, totalPages: 50, onPageChange: () => {} },
  render: () => {
    const [page, setPage] = useState(1);
    return <Pagination currentPage={page} totalPages={50} onPageChange={setPage} />;
  },
};

export const AtEnd: Story = {
  args: { currentPage: 50, totalPages: 50, onPageChange: () => {} },
  render: () => {
    const [page, setPage] = useState(50);
    return <Pagination currentPage={page} totalPages={50} onPageChange={setPage} />;
  },
};

export const FewPages: Story = {
  args: { currentPage: 2, totalPages: 3, onPageChange: () => {} },
  render: () => {
    const [page, setPage] = useState(2);
    return <Pagination currentPage={page} totalPages={3} onPageChange={setPage} />;
  },
};
