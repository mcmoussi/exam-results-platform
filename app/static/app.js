const element = id => document.getElementById(id);

const form = element("search-form");
const candidate = element("candidate");
const submit = element("submit");
const result = element("result");
const error = element("error");
const examples = document.querySelectorAll("[data-id]");

async function checkHealth() {
  let available = false;

  try {
    const response = await fetch("/health/ready", {
      signal: AbortSignal.timeout(3000),
      cache: "no-store"
    });
    available = response.ok;
  } catch {
    available = false;
  }

  element("health").textContent = available
    ? "Service operational"
    : "Service unavailable";

  element("dot").className = available ? "online" : "offline";
}

async function loadVersion() {
  try {
    const response = await fetch("/version", {
      signal: AbortSignal.timeout(3000)
    });

    if (!response.ok) return;

    const data = await response.json();

    element("version").textContent =
      `${data.environment} · ${data.version}`;
  } catch {
    element("version").textContent = "";
  }
}

function showError(message) {
  error.textContent = message;
  error.hidden = false;
}

form.addEventListener("submit", async event => {
  event.preventDefault();

  const id = candidate.value.trim();

  result.hidden = true;
  error.hidden = true;

  submit.disabled = true;
  submit.textContent = "Searching...";
  candidate.disabled = true;
  examples.forEach(button => button.disabled = true);

  try {
    const response = await fetch(
      `/api/results/${encodeURIComponent(id)}`,
      {
        signal: AbortSignal.timeout(5000),
        cache: "no-store"
      }
    );

    if (response.status === 404) {
      showError("Candidate not found. Please check your number.");
      return;
    }

    if (response.status === 422) {
      showError("Please enter a valid six-digit candidate number.");
      return;
    }

    if (!response.ok) {
      showError("Service temporarily unavailable. Please try again later.");
      return;
    }

    const data = await response.json();
    const passed = data.status === "Passed";

    element("name").textContent = data.name;
    element("exam").textContent = data.exam;
    element("score").textContent = data.score;
    element("status").textContent = data.status;
    element("status").className = passed ? "passed" : "failed";

    element("bar").style.width = `${data.score / 20 * 100}%`;
    element("bar").style.background = passed ? "#16a34a" : "#dc2626";

    result.hidden = false;

  } catch (exception) {
    showError(
      exception.name === "TimeoutError"
        ? "Request timed out. Please try again."
        : "Unable to reach the server. Please try again."
    );
  } finally {
    submit.disabled = false;
    submit.textContent = "View results →";
    candidate.disabled = false;
    examples.forEach(button => button.disabled = false);
  }
});

examples.forEach(button => {
  button.addEventListener("click", () => {
    candidate.value = button.dataset.id;
    form.requestSubmit();
  });
});

checkHealth();
loadVersion();
setInterval(checkHealth, 30000);
