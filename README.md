# Telco Cloud-Native LLMOps: showcase

[![validate-manifests](https://github.com/BOURADArayan/telco-llmops-showcase/actions/workflows/validate.yml/badge.svg)](https://github.com/BOURADArayan/telco-llmops-showcase/actions/workflows/validate.yml)
![Kubernetes](https://img.shields.io/badge/Kubernetes-kind-326ce5)
![Argo CD](https://img.shields.io/badge/GitOps-Argo%20CD-ef7b4d)
![llama.cpp](https://img.shields.io/badge/serving-llama.cpp%20(CPU)-555)
![License](https://img.shields.io/badge/license-MIT-green)

Public showcase of **Mastering Telco Cloud-Native LLMOps (Intermediate)**, a hands-on training course I designed and built as a Telco Cloud / DevOps Engineer at [Lablabee](https://lablabee.com).

The full course (lab guides, solutions and the pre-built lab environment) is not published here. This repository explains what the course covers and how it is built, and includes a **small mini-demo I wrote from scratch** that you can run on a laptop.

![Architecture](docs/architecture.svg)

---

## The problem

Telecom operators want to run language models **inside their own cloud-native platforms**, close to the network and the data, often **without GPUs**. Serving the model is only the start: they also need versioned releases, automated checks, rollbacks and observability, the same way they already run network functions on Kubernetes.

The course teaches that operational layer, **LLMOps**, on a telco-style Kubernetes platform.

## What the course covers

| Part | Topic | What learners do |
|---|---|---|
| 1 | Serving a model on CPU | Run a quantized model with llama.cpp on Kubernetes and query it from the terminal |
| 2 | CI/CD for models | Build a GitLab pipeline that validates and tests every model change |
| 3 | GitOps delivery | Let Argo CD deploy and roll back the model server and its chat interface from Git |
| 4 | Observability | Track tokens per second, load and resource usage in Prometheus and Grafana |
| 5 | Advanced | Go further with production patterns for telco environments |

> Learners start in a ready-made environment: a Kubernetes cluster with GitLab, Argo CD and Grafana already installed, built as a machine image with **Packer**. The labs focus on LLMOps practice, not installation.

## My role

- Designed the course outline, the learning path and the hands-on scenarios.
- Built the lab environment and automated it with **Packer**.
- Wrote the lab guides, the deployment procedures and the verification steps.
- Chose the design: CPU-only serving so it runs anywhere, and **pull-based GitOps** so the pipeline never holds production cluster credentials.

## Tech stack

`Kubernetes (kind)` · `llama.cpp` · `GGUF quantized models` · `Kustomize` · `GitLab CI/CD` · `Argo CD` · `Prometheus` · `Grafana` · `Packer` · `Linux`

---

## Mini-demo

> **Note:** this repository only contains a **small public demo** of the course idea. The real labs, their guides and the lab environment are not published.

The demo follows the same path as the course, in three short steps:

| Step | Same idea as the course | What you get |
|---|---|---|
| **1. Serve** | A quantized model on CPU in Kubernetes, used from the terminal only | `llm-server` (llama.cpp) + an OpenAI-compatible API |
| **2. GitOps** | Argo CD takes over the deployment from Git; the **chat interface is deployed only through Argo CD** | Model server + `chat-ui`, auto-synced, self-healing |
| **3. Observe** | Prometheus and Grafana watch the model | Tokens/s, requests in progress, CPU usage |

The model is **Qwen2.5 0.5B Instruct (Q4_K_M, about 400 MB)**, small enough to answer in a few seconds on 2 CPU cores.

### What is in it

```
mini-demo/
├── k8s/
│   ├── base/                 step 1: namespace, PVC, llama.cpp Deployment, Service
│   │   └── model.env         ← which model to serve: editing this is a "release"
│   └── gitops/               step 2: base + chat UI (what Argo CD deploys)
│       └── chat-ui/          small web chat (nginx) that talks to /v1/chat/completions
├── argocd/application.yaml   Argo CD app: auto-sync, prune, self-heal
├── monitoring/               step 3: PodMonitor + Grafana dashboard
├── scripts/                  1-serve.sh · 2-gitops.sh · 3-observe.sh · ask.sh · down.sh
└── .gitlab-ci.yml            reference GitLab pipeline: validate → smoke-test → release
```

### Step 1: serve the model and use it from the terminal

Requirements: Docker, [kind](https://kind.sigs.k8s.io/), kubectl.

```bash
git clone https://github.com/BOURADArayan/telco-llmops-showcase.git
cd telco-llmops-showcase/mini-demo

./scripts/1-serve.sh
kubectl -n llm-demo port-forward svc/llm-server 8080:8080 &
./scripts/ask.sh "What is a 5G network slice?"
```

No web interface at this stage: the model is only reachable through its API, like in the first lab of the course.

### Step 2: hand the deployment over to Git (Argo CD)

```bash
./scripts/2-gitops.sh
kubectl -n llm-demo port-forward svc/chat-ui 8081:80     # open http://localhost:8081
```

Argo CD now deploys `k8s/gitops` from this repository: the model server **and** the chat interface. From here on, Git is the only way to change the cluster:

1. Edit `mini-demo/k8s/base/model.env` (for example raise `THREADS` or point `MODEL_URL` to another GGUF file).
2. Commit and push.
3. CI validates the manifests. Kustomize gives the ConfigMap a new hash, so Argo CD **rolls out a new pod automatically**.
4. To roll back, run `git revert`. If someone edits the cluster by hand, Argo CD puts it back (self-heal).

> To run step 2 against your own copy, fork the repo and change `repoURL` in `argocd/application.yaml`.

### Step 3: observe

Requires Helm.

```bash
./scripts/3-observe.sh
kubectl -n monitoring port-forward svc/monitoring-grafana 3001:80   # open http://localhost:3001 (3001 avoids clashes with a local Grafana)
```

Import the dashboard (from the UI, or with curl while the port-forward runs):

```bash
GPASS=$(kubectl -n monitoring get secret monitoring-grafana -o jsonpath='{.data.admin-password}' | base64 -d)
curl -s -u admin:$GPASS -H "Content-Type: application/json" -X POST http://localhost:3001/api/dashboards/db \
  -d "{\"dashboard\": $(cat monitoring/grafana-dashboard.json), \"overwrite\": true}"
```

Then open `http://localhost:3001/d/llm-cpu` to see generation speed, prompt speed, requests in progress and CPU usage of the model.

### Troubleshooting

If the pod stays `Pending` and `kubectl -n kube-system get pods` shows `kube-proxy` in `CrashLoopBackOff` with `too many open files`, raise the inotify limits and recreate the cluster:

```bash
sudo sysctl fs.inotify.max_user_watches=524288 fs.inotify.max_user_instances=512
./scripts/down.sh && ./scripts/1-serve.sh
```

If Argo CD does not pick up a new commit, force it to re-read the repository:

```bash
kubectl -n argocd annotate application llm-server argocd.argoproj.io/refresh=hard --overwrite
```

### Clean up

```bash
./scripts/down.sh
```

---

## Screenshots

<!--
  Add your own captures to docs/screenshots/ and uncomment:

![Chat UI deployed by Argo CD](docs/screenshots/chat-ui.png)
![Argo CD: application synced](docs/screenshots/argocd-synced.png)
![GitLab pipeline](docs/screenshots/pipeline.png)
![Grafana dashboard](docs/screenshots/grafana.png)
![Demo](docs/demo.gif)
-->

## About me

**Rayan Bourada**, Telco Cloud & DevOps Engineer at Lablabee. Master's in Network & Telecommunications Engineering (USTHB).

[Portfolio](https://bouradarayan.github.io) · [LinkedIn](https://www.linkedin.com/in/rayan-bourada-0005b4286) · [GitHub](https://github.com/BOURADArayan)

---

<sub>The mini-demo code in this repository is my own and is released under the MIT license. The full course content belongs to Lablabee and is not included.</sub>
