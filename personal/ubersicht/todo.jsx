import { run } from "uebersicht";

export const command =
  "/opt/homebrew/bin/task status:pending export 2>/dev/null";

export const refreshFrequency = 3500;

const MAX_ROWS = 10;

/* ---------------- STYLES ---------------- */

export const className = `
  top: 5%;
  right: 78%;
  width: 540px;
  font-family: -apple-system;
  color: #f2f3f5;

  .card {
    backdrop-filter: blur(28px);
    background: rgba(18,20,26,0.65);
    border-radius: 20px;
    overflow: hidden;
    box-shadow: 0 25px 70px rgba(0,0,0,0.6);
  }

  .header {
    display:flex;
    padding:14px;
  }

  .title {
    font-weight:600;
  }

  .count {
    margin-left:auto;
    opacity:0.6;
  }

  .section {
    padding: 8px 10px;
    font-size: 11px;
    font-weight: 700;
    opacity: 0.6;
  }

  .row {
    display:grid;
    grid-template-columns:1fr auto;
    padding:10px;
    margin:6px 8px;
    border-radius:12px;
    background:rgba(255,255,255,0.05);
    cursor:pointer;
    transition:0.15s;
  }

  .row:hover {
    transform:translateY(-1px);
    background:rgba(255,255,255,0.08);
  }

  .desc {
    display:flex;
    gap:8px;
    align-items:center;
    overflow:hidden;
  }

  .accent {
    width:4px;
    height:16px;
    border-radius:3px;
    flex-shrink:0;
  }

  .taskid {
    min-width:32px;
    color:#7dd3fc;
    font-weight:600;
    font-size:11px;
    font-family:Menlo, Monaco, monospace;
    flex-shrink:0;
  }

  .text {
    font-size:13.5px;
    white-space:nowrap;
    overflow:hidden;
    text-overflow:ellipsis;
  }

  .meta {
    display:flex;
    gap:8px;
    align-items:center;
  }

  .project {
    font-size:11px;
    padding:2px 6px;
    border-radius:4px;
  }

  .due {
    font-size:11px;
    min-width:70px;
    text-align:right;
  }

  .due.overdue { color:#ff6b6b; }
  .due.today { color:#ffb24d; }
  .due.soon { color:#ffd479; }
  .due.future { color:#9aa0a6; }
  .due.none { color:#555; }
`;

/* ---------------- HELPERS ---------------- */

function projectColor(name) {
  let hash = 0;

  for (let i = 0; i < name.length; i++) {
    hash = (hash * 31 + name.charCodeAt(i)) >>> 0;
  }

  return `hsl(${hash % 360}, 70%, 55%)`;
}

function parseDate(s) {
  if (!s) return null;

  const m = /^(\d{4})(\d{2})(\d{2})/.exec(s);

  if (!m) return null;

  return new Date(+m[1], m[2] - 1, +m[3]);
}

const MONTHS = [
  "Jan","Feb","Mar","Apr","May","Jun",
  "Jul","Aug","Sep","Oct","Nov","Dec"
];

function dueInfo(date) {
  if (!date) return { label: "—", cls: "none" };

  const now = new Date();
  const today = new Date(
    now.getFullYear(),
    now.getMonth(),
    now.getDate()
  );

  const diff = Math.round((date - today) / 86400000);

  if (diff < 0) {
    return {
      label: `${MONTHS[date.getMonth()]} ${date.getDate()}`,
      cls: "overdue"
    };
  }

  if (diff === 0) {
    return {
      label: "Today",
      cls: "today"
    };
  }

  if (diff === 1) {
    return {
      label: "Tomorrow",
      cls: "soon"
    };
  }

  if (diff <= 6) {
    return {
      label: ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][date.getDay()],
      cls: "soon"
    };
  }

  return {
    label: `${MONTHS[date.getMonth()]} ${date.getDate()}`,
    cls: "future"
  };
}

/* ---------------- RENDER ---------------- */

export const render = ({ output }) => {
  let tasks = [];

  try {
    tasks = JSON.parse((output || "").trim() || "[]");
  } catch {
    return <div className="card">Parse error</div>;
  }

  tasks.forEach(t => {
    t._due = parseDate(t.due);
  });

  tasks.sort((a, b) => {
    if (a._due && b._due) return a._due - b._due;
    if (a._due) return -1;
    if (b._due) return 1;
    return (b.urgency || 0) - (a.urgency || 0);
  });

  const today = [];
  const backlog = [];

  const now = new Date();

  tasks.forEach(t => {
    if (t._due && (t._due - now) < 86400000) {
      today.push(t);
    } else {
      backlog.push(t);
    }
  });

  /* STRICT LIMIT OF 10 TOTAL ROWS */

  const visibleToday = today.slice(0, MAX_ROWS);

  const visibleBacklog = backlog.slice(
    0,
    Math.max(0, MAX_ROWS - visibleToday.length)
  );

  function renderList(list, title) {
    if (list.length === 0) return null;

    return (
      <div>
        <div className="section">{title}</div>

        {list.map(t => {
          const color = t.project
            ? projectColor(t.project)
            : "#666";

          const di = dueInfo(t._due);

          return (
            <div className="row" key={t.uuid}>
              <div className="desc">
                <div
                  className="accent"
                  style={{ background: color }}
                />

                <div className="taskid">
                  {t.id}
                </div>

                <div className="text">
                  {t.description}
                </div>
              </div>

              <div className="meta">
                {t.project && (
                  <div
                    className="project"
                    style={{
                      color,
                      border: `1px solid ${color}`
                    }}
                  >
                    {t.project}
                  </div>
                )}

                <div className={`due ${di.cls}`}>
                  {di.label}
                </div>
              </div>
            </div>
          );
        })}
      </div>
    );
  }

  return (
    <div className="card">
      <div className="header">
        <div className="title">Tasks</div>
        <div className="count">
          {tasks.length}
        </div>
      </div>

      {renderList(visibleToday, "🔥 TODAY")}
      {renderList(visibleBacklog, "🧊 BACKLOG")}
    </div>
  );
};
