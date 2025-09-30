# todo.jac
import from uuid { uuid4 };
import from byllm { Model };            # byLLM integration

# configure LLM (change model_name as you prefer)
glob llm = Model(model_name = "gemini/gemini-2.0-flash");

# Task node
node Task {
    has id: str;
    has title: str;
    has desc: str = "";
    has done: bool = false;
    has tags: list[str] = [];
}

# --- AI helpers (byLLM typed functions) ---
# byLLM will auto-generate prompts to return list[str]
def suggest_tags(title: str, desc: str) -> list[str] by llm();

# summarize a text blob
def summarize_tasks(tasks_text: str) -> str by llm();

# --- CRUD walkers ---
walker add_task {
    has title: str;
    has desc: str = "";
    has tags: list[str] = [];  # optional override

    can create with `root entry {
        tags_to_use = self.tags;
        if len(tags_to_use) == 0 {
            tags_to_use = suggest_tags(self.title, self.desc);
        }
        new_task = Task(
            id = "task_" + str(uuid4()),
            title = self.title,
            desc = self.desc,
            tags = tags_to_use
        );
        here ++> new_task;
        report {"message":"created","id": new_task.id, "tags": new_task.tags};
    }
}

walker list_tasks {
    can fetch with `root entry {
        all = [-->(`?Task)];
        data = [
            {"id": n.id, "title": n.title, "desc": n.desc, "done": n.done, "tags": n.tags}
            for n in all
        ];
        report {"tasks": data, "total": len(data)};
    }
}

walker complete_task {
    has id: str;
    can mark with `root entry {
        matches = [n for n in [-->(`?Task)] if n.id == self.id];
        if len(matches) == 0 {
            report {"error":"not found"};
            return;
        }
        matches[0].done = true;
        report {"message":"updated","id": self.id};
    }
}

walker delete_task {
    has id: str;
    can remove with `root entry {
        matches = [n for n in [-->(`?Task)] if n.id == self.id];
        if len(matches) == 0 {
            report {"error":"not found"};
            return;
        }
        here -->> matches[0];
        report {"message":"deleted","id": self.id};
    }
}

walker get_summary {
    can summary with `root entry {
        all = [-->(`?Task)];
        lines = [ n.title + " | done:" + str(n.done) + " | tags:" + ",".join(n.tags) for n in all ];
        txt = "\n".join(lines);
        summary = summarize_tasks(txt);
        report {"summary": summary};
    }

