import fs from "node:fs";
import path from "node:path";

const raw = fs.readFileSync(0, "utf8").trim();
let payload = {};
try {
  payload = raw ? JSON.parse(raw) : {};
} catch {
  // Malformed stdin: fail open so a broken payload never deadlocks the session.
  process.exit(0);
}

const event = payload.hookEventName || "";
const convId = String(payload.conversationId || "default").replace(/[^a-zA-Z0-9_-]/g, "_");
const artifactDir = payload.artifactDirectoryPath ? String(payload.artifactDirectoryPath) : "";
const scratchDir = artifactDir ? path.join(artifactDir, "scratch") : "";
const markerFile = scratchDir ? path.join(scratchDir, `.linear_checked_${convId}`) : "";

const recordLinearCheck = () => {
  if (!markerFile) return;
  try {
    fs.mkdirSync(scratchDir, { recursive: true });
    fs.writeFileSync(markerFile, `${new Date().toISOString()}\n`, "utf8");
  } catch {
    // Ignore filesystem errors; transcript fallback still works.
  }
};

const hasCheckedLinear = () => {
  if (markerFile && fs.existsSync(markerFile)) {
    return true;
  }
  const transcript = payload.transcriptPath ? String(payload.transcriptPath) : "";
  if (transcript && fs.existsSync(transcript)) {
    try {
      const content = fs.readFileSync(transcript, "utf8");
      if (content.includes("linear_linear") && content.includes("list_issues")) {
        recordLinearCheck();
        return true;
      }
    } catch {
      // Ignore unreadable transcript.
    }
  }
  return false;
};

if (event === "SessionStart") {
  const message =
    'Before starting new work: check Linear (team AND, project "Website v3") for issues with status "In Review" and label "agent:claude" (view "Needs review") and review those PRs first (end reviews with `Approved-by: antigravity` or `Changes-requested-by: antigravity`). Tell Andreas briefly what is waiting.';
  process.stdout.write(
    JSON.stringify({
      injectSteps: [{ systemMessage: { systemMessage: message } }],
    }) + "\n",
  );
  process.exit(0);
}

if (event === "PostToolUse") {
  const args = payload.toolCall?.args || {};
  if (!payload.error && args.ServerName === "linear_linear" && args.ToolName === "list_issues") {
    recordLinearCheck();
  }
  process.stdout.write("{}\n");
  process.exit(0);
}

if (event === "PreToolUse") {
  const cmd = String(payload.toolCall?.args?.CommandLine || "");
  const startsNewWorkOrPr =
    /(?:^|[;&\s])git(?:\s+-C\s+(?:"[^"]+"|\S+))?\s+(?:worktree\s+add|checkout\s+-b|switch\s+-c)\b|(?:^|[;&\s])gh\s+pr\s+create\b/i.test(
      cmd,
    );

  if (startsNewWorkOrPr && !hasCheckedLinear()) {
    process.stdout.write(
      JSON.stringify({
        decision: "deny",
        reason:
          'Check Linear first: call linear_linear/list_issues (team "AndreasValdal", project "Website v3") to inspect In Review issues labelled agent:claude before creating a worktree/branch or opening a PR.',
      }) + "\n",
    );
    process.exit(0);
  }

  process.stdout.write(JSON.stringify({ decision: "ask" }) + "\n");
  process.exit(0);
}

process.stdout.write("{}\n");
