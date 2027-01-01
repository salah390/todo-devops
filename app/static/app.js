const taskList = document.querySelector("#task-list");
const taskForm = document.querySelector("#task-form");
const taskInput = document.querySelector("#task-input");
const searchInput = document.querySelector("#search-input");
const toastRegion = document.querySelector("#toast-region");

let tasks = [];
let currentFilter = "all";
let searchTerm = "";

const icons = {
  edit: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m14 5 5 5M4 20l4.4-.9L19 8.5a2.1 2.1 0 0 0-3-3L5.4 16.1 4 20Z"/></svg>',
  delete: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M10 11v6m4-6v6M6 7l1 13h10l1-13M9 7V4h6v3"/></svg>',
};

function showToast(message, isError = false) {
  toastRegion.replaceChildren();
  const toast = document.createElement("div");
  toast.className = `toast${isError ? " toast-error" : ""}`;
  toast.textContent = message;
  toastRegion.append(toast);
  window.setTimeout(() => toast.remove(), 3200);
}

async function request(path, options = {}) {
  const response = await fetch(path, {
    ...options,
    headers: {
      ...(options.body ? { "Content-Type": "application/json" } : {}),
      ...options.headers,
    },
  });
  if (!response.ok) {
    let message = "Une erreur est survenue. Réessayez.";
    try {
      const body = await response.json();
      if (typeof body.detail === "string") message = body.detail;
    } catch {
      // Keep the readable generic message for non-JSON API responses.
    }
    throw new Error(message);
  }
  return response.status === 204 ? null : response.json();
}

function updateSummary() {
  const total = tasks.length;
  const completed = tasks.filter((task) => task.done).length;
  const pending = total - completed;
  const percent = total ? Math.round((completed / total) * 100) : 0;

  document.querySelector("#completed-count").textContent = completed;
  document.querySelector("#total-count").textContent = total;
  document.querySelector("#pending-count").textContent = pending;
  document.querySelector("#done-count").textContent = completed;
  document.querySelector("#list-count").textContent = total;
  document.querySelector("#nav-count").textContent = total;
  document.querySelector("#progress-percent").textContent = `${percent}%`;
  document.querySelector("#progress-ring").style.setProperty("--progress", `${percent}%`);
  document.querySelector("#progress-ring").setAttribute("aria-label", `${percent} % des tâches terminées`);

  const message = total === 0
    ? "Ajoutez une tâche pour commencer en douceur."
    : pending === 0
      ? "Tout est fait. Prenez un instant pour souffler."
      : `${pending} tâche${pending > 1 ? "s" : ""} vous attend${pending > 1 ? "ent" : ""}. Vous avancez à votre rythme.`;
  document.querySelector("#progress-message").textContent = message;
}

function iconButton(label, icon, className) {
  const button = document.createElement("button");
  button.type = "button";
  button.className = `icon-button ${className}`;
  button.setAttribute("aria-label", label);
  button.innerHTML = icon;
  return button;
}

function taskRow(task, index) {
  const row = document.createElement("article");
  row.className = `task-row${task.done ? " is-done" : ""}`;
  row.style.setProperty("--row-index", index);

  const check = document.createElement("button");
  check.type = "button";
  check.className = "task-check";
  check.setAttribute("aria-label", task.done ? `Marquer ${task.title} comme à faire` : `Terminer ${task.title}`);
  check.setAttribute("aria-pressed", String(task.done));
  if (task.done) check.innerHTML = '<svg viewBox="0 0 20 20" aria-hidden="true"><path d="m4 10 4 4 8-8"/></svg>';
  check.addEventListener("click", () => updateTask(task, { done: !task.done }));

  const content = document.createElement("div");
  content.className = "task-content";
  const title = document.createElement("p");
  title.className = "task-title";
  title.textContent = task.title;
  const meta = document.createElement("span");
  meta.className = "task-meta";
  meta.textContent = task.done ? "Terminée" : "À faire";
  content.append(title, meta);

  const actions = document.createElement("div");
  actions.className = "task-actions";
  const edit = iconButton(`Modifier ${task.title}`, icons.edit, "edit-action");
  edit.addEventListener("click", () => {
    const updatedTitle = window.prompt("Modifier la tâche", task.title);
    if (updatedTitle === null) return;
    const trimmedTitle = updatedTitle.trim();
    if (!trimmedTitle || trimmedTitle === task.title) return;
    updateTask(task, { title: trimmedTitle });
  });
  const remove = iconButton(`Supprimer ${task.title}`, icons.delete, "delete-action");
  remove.addEventListener("click", async () => {
    if (!window.confirm(`Supprimer « ${task.title} » ?`)) return;
    try {
      await request(`/tasks/${task.id}`, { method: "DELETE" });
      tasks = tasks.filter((item) => item.id !== task.id);
      render();
      showToast("Tâche supprimée.");
    } catch (error) {
      showToast(error.message, true);
    }
  });
  actions.append(edit, remove);
  row.append(check, content, actions);
  return row;
}

function renderEmptyState() {
  const empty = document.createElement("div");
  empty.className = "empty-state";
  const art = document.createElement("div");
  art.className = "empty-art";
  art.setAttribute("aria-hidden", "true");
  art.innerHTML = '<svg viewBox="0 0 80 80" fill="none"><path d="M23 18h34a7 7 0 0 1 7 7v39H16V25a7 7 0 0 1 7-7Z" fill="#f3f0ff" stroke="#d8d1ff" stroke-width="2"/><path d="M29 12h22a4 4 0 0 1 4 4v7H25v-7a4 4 0 0 1 4-4Z" fill="#fff" stroke="#d8d1ff" stroke-width="2"/><path d="M28 37h24M28 46h24M28 55h15" stroke="#9489df" stroke-linecap="round" stroke-width="3"/><circle cx="60" cy="59" r="11" fill="#dff7ee"/><path d="m55 59 3 3 6-7" stroke="#2b9c75" stroke-linecap="round" stroke-linejoin="round" stroke-width="2"/></svg>';
  const title = document.createElement("strong");
  const detail = document.createElement("p");
  if (searchTerm) {
    title.textContent = "Aucun résultat";
    detail.textContent = "Essayez un autre mot-clé pour retrouver votre tâche.";
  } else if (currentFilter === "done") {
    title.textContent = "Pas encore de tâche terminée";
    detail.textContent = "Les tâches accomplies apparaîtront ici.";
  } else if (currentFilter === "active") {
    title.textContent = "Tout est à jour";
    detail.textContent = "Vous avez terminé toutes vos tâches. Bien joué !";
  } else {
    title.textContent = "Votre espace est prêt";
    detail.textContent = "Ajoutez une première tâche pour organiser votre journée.";
  }
  empty.append(art, title, detail);
  return empty;
}

function render() {
  updateSummary();
  const visibleTasks = tasks.filter((task) => {
    const matchesFilter = currentFilter === "all"
      || (currentFilter === "done" ? task.done : !task.done);
    return matchesFilter && task.title.toLocaleLowerCase("fr").includes(searchTerm);
  });

  taskList.replaceChildren();
  taskList.setAttribute("aria-busy", "false");
  if (visibleTasks.length === 0) {
    taskList.append(renderEmptyState());
    return;
  }
  const fragment = document.createDocumentFragment();
  visibleTasks.forEach((task, index) => fragment.append(taskRow(task, index)));
  taskList.append(fragment);
}

async function updateTask(task, changes) {
  try {
    const updated = await request(`/tasks/${task.id}`, {
      method: "PUT",
      body: JSON.stringify({ title: changes.title ?? task.title, done: changes.done ?? task.done }),
    });
    tasks = tasks.map((item) => item.id === updated.id ? updated : item);
    render();
    showToast(changes.done === true ? "Bien joué, tâche terminée." : "Modifications enregistrées.");
  } catch (error) {
    showToast(error.message, true);
  }
}

taskForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  const title = taskInput.value.trim();
  if (!title) {
    taskInput.focus();
    return;
  }
  const submitButton = taskForm.querySelector("button[type=submit]");
  submitButton.disabled = true;
  try {
    const created = await request("/tasks", {
      method: "POST",
      body: JSON.stringify({ title, done: false }),
    });
    tasks = [created, ...tasks];
    taskInput.value = "";
    currentFilter = "all";
    document.querySelectorAll(".filter-tab").forEach((tab) => {
      const selected = tab.dataset.filter === currentFilter;
      tab.classList.toggle("is-selected", selected);
      tab.setAttribute("aria-pressed", String(selected));
    });
    render();
    showToast("Votre tâche est ajoutée.");
    taskInput.focus();
  } catch (error) {
    showToast(error.message, true);
  } finally {
    submitButton.disabled = false;
  }
});

document.querySelectorAll(".filter-tab").forEach((tab) => {
  tab.addEventListener("click", () => {
    currentFilter = tab.dataset.filter;
    document.querySelectorAll(".filter-tab").forEach((item) => {
      const selected = item === tab;
      item.classList.toggle("is-selected", selected);
      item.setAttribute("aria-pressed", String(selected));
    });
    render();
  });
});

searchInput.addEventListener("input", () => {
  searchTerm = searchInput.value.trim().toLocaleLowerCase("fr");
  render();
});

document.addEventListener("keydown", (event) => {
  if (event.key === "/" && document.activeElement !== taskInput && document.activeElement !== searchInput) {
    event.preventDefault();
    searchInput.focus();
  }
  if (event.key === "Escape" && document.activeElement === searchInput) {
    searchInput.value = "";
    searchInput.blur();
    searchTerm = "";
    render();
  }
});

async function loadTasks() {
  try {
    tasks = (await request("/tasks")).sort((left, right) => right.id - left.id);
    render();
  } catch (error) {
    taskList.setAttribute("aria-busy", "false");
    taskList.replaceChildren();
    const failure = document.createElement("div");
    failure.className = "load-error";
    const title = document.createElement("strong");
    title.textContent = "Impossible de charger vos tâches";
    const detail = document.createElement("p");
    detail.textContent = "Vérifiez votre connexion puis réessayez.";
    const retry = document.createElement("button");
    retry.className = "retry-button";
    retry.type = "button";
    retry.textContent = "Réessayer";
    retry.addEventListener("click", loadTasks);
    failure.append(title, detail, retry);
    taskList.append(failure);
    showToast(error.message, true);
  }
}

const today = new Intl.DateTimeFormat("fr-FR", {
  weekday: "long",
  day: "numeric",
  month: "long",
});
document.querySelector("#today-label").textContent = today.format(new Date()).toLocaleUpperCase("fr-FR");
loadTasks();
