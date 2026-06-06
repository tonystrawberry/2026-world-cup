export type ConnectionState =
  | "connecting"
  | "open"
  | "reconnecting"
  | "closed"
  | "error";

const LABELS: Record<ConnectionState, string> = {
  connecting: "Connecting…",
  open: "Live",
  reconnecting: "Reconnecting…",
  closed: "Stream closed",
  error: "Connection error",
};

const STYLES: Record<ConnectionState, string> = {
  connecting: "bg-amber-500/20 text-amber-200",
  open: "bg-emerald-500/20 text-emerald-200",
  reconnecting: "bg-amber-500/20 text-amber-200 animate-pulse",
  closed: "bg-slate-700 text-slate-300",
  error: "bg-red-500/20 text-red-200",
};

export function ConnectionStatus({ state }: { state: ConnectionState }) {
  return (
    <span className={`inline-flex items-center rounded-full px-3 py-1 text-xs font-medium ${STYLES[state]}`}>
      <span className="mr-2 inline-block h-2 w-2 rounded-full bg-current" />
      {LABELS[state]}
    </span>
  );
}
