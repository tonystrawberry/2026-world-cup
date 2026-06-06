export default function LearnPage() {
  return (
    <article className="mx-auto max-w-3xl space-y-10">
      <header className="space-y-3">
        <p className="text-sm font-semibold uppercase tracking-widest text-emerald-400">Guide</p>
        <h1 className="text-4xl font-bold tracking-tight text-white">
          Understanding Server-Sent Events
        </h1>
        <p className="text-lg leading-relaxed text-slate-400">
          This project uses SSE to push World Cup match updates from a Rails API to your browser in
          real time. SSE is a one-way stream: the server sends, the client listens.
        </p>
      </header>

      <section className="space-y-4">
        <h2 className="text-2xl font-semibold text-white">Connection lifecycle</h2>
        <ol className="space-y-4">
          {[
            {
              title: "Open",
              body: (
                <>
                  the browser creates an <Code>EventSource</Code> to{" "}
                  <Code>GET /api/v1/matches/:id/stream</Code>
                </>
              ),
            },
            {
              title: "Replay",
              body: (
                <>
                  the server sends any missed events (using <Code>Last-Event-ID</Code> on reconnect)
                </>
              ),
            },
            {
              title: "Live push",
              body: "new goals, cards, and substitutions arrive as named SSE events",
            },
            {
              title: "Close",
              body: (
                <>
                  when the match ends, the server sends <Code>match_end</Code> and closes the stream
                </>
              ),
            },
          ].map((step, index) => (
            <li
              key={step.title}
              className="flex gap-4 rounded-xl border border-slate-800 bg-slate-900/60 p-4"
            >
              <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-emerald-500/20 text-sm font-bold text-emerald-300">
                {index + 1}
              </span>
              <p className="text-slate-300">
                <span className="font-semibold text-white">{step.title}</span> — {step.body}
              </p>
            </li>
          ))}
        </ol>
      </section>

      <section className="space-y-4">
        <h2 className="text-2xl font-semibold text-white">Named events</h2>
        <p className="leading-relaxed text-slate-400">
          Each SSE message has an <Code>event:</Code> type (e.g. <Code>goal</Code>) and a JSON{" "}
          <Code>data:</Code> payload. See{" "}
          <Code>api/app/controllers/api/v1/streams_controller.rb</Code> for the server side and{" "}
          <Code>web/hooks/useMatchStream.ts</Code> for the client.
        </p>
      </section>

      <section className="space-y-4">
        <h2 className="text-2xl font-semibold text-white">SSE vs polling vs WebSockets</h2>
        <div className="overflow-x-auto rounded-xl border border-slate-800">
          <table className="w-full text-left text-sm">
            <thead className="bg-slate-900">
              <tr className="border-b border-slate-800">
                <th className="px-4 py-3 font-semibold text-slate-300">Approach</th>
                <th className="px-4 py-3 font-semibold text-slate-300">Direction</th>
                <th className="px-4 py-3 font-semibold text-slate-300">Best for</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800 bg-slate-900/40">
              <tr>
                <td className="px-4 py-3 font-medium text-emerald-400">SSE (this app)</td>
                <td className="px-4 py-3 text-slate-300">Server → client</td>
                <td className="px-4 py-3 text-slate-400">Live scores, notifications, feeds</td>
              </tr>
              <tr>
                <td className="px-4 py-3 font-medium text-white">Polling</td>
                <td className="px-4 py-3 text-slate-300">Client requests repeatedly</td>
                <td className="px-4 py-3 text-slate-400">Simple but wasteful; higher latency</td>
              </tr>
              <tr>
                <td className="px-4 py-3 font-medium text-white">WebSockets</td>
                <td className="px-4 py-3 text-slate-300">Bidirectional</td>
                <td className="px-4 py-3 text-slate-400">
                  Chat, multiplayer games, collaborative editing
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>

      <section className="space-y-4 rounded-2xl border border-emerald-500/20 bg-emerald-500/5 p-6">
        <h2 className="text-2xl font-semibold text-white">Why SSE for live sports?</h2>
        <p className="leading-relaxed text-slate-300">
          Match updates are one-way: the server knows when a goal happens and pushes it to fans. You
          don&apos;t need the fan to send data back over the same connection. SSE runs over normal
          HTTP, works with load balancers, and <Code>EventSource</Code> reconnects automatically —
          perfect for a live timeline like this one.
        </p>
      </section>
    </article>
  );
}

function Code({ children }: { children: React.ReactNode }) {
  return (
    <code className="rounded bg-slate-800 px-1.5 py-0.5 font-mono text-sm text-emerald-300">
      {children}
    </code>
  );
}
