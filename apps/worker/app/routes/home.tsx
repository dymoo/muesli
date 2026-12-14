import { MuesliDashboard } from "../components/dashboard/MuesliDashboard.tsx";

export function meta() {
  return [
    { title: "Muesli · Meetings" },
    { name: "description", content: "Private read-only meeting library." },
  ];
}

export default function HomeRoute() {
  return <MuesliDashboard mode="cloud" />;
}
