---
name: review-ansible
description: Deep code review skill for Ansible playbooks, roles, tasks, and inventories. Checks for idempotency, security practices, variable handling, and role structure. Provides specific fix suggestions.
when_to_use: Activate when reviewing changes to infra/ansible/ or any Ansible files. Called from quality-gate Step 9 when Ansible files changed.
---

# Ansible Code Review

This skill guides a focused, one-shot code review of Ansible code changes. It covers playbooks, roles, tasks, handlers, templates, and inventory configuration.

## When to Use

- When `infra/ansible/**` files are in the PR diff
- When `.yml` files in `playbooks/`, `roles/`, or `inventory/` change
- When reviewing new roles, tasks, or playbook modifications

**Never use this skill for:** Kubernetes manifests, Terraform configs, or non-Ansible infrastructure code.

## Review Checklist

### Playbooks

1. **Structure**
   - Playbooks should have clear `name` descriptions
   - Use `hosts` with explicit groups, not `all` unless justified
   - `become: true` should be at play level, not task level (unless specific task needs it)
   - `gather_facts: true` is the default — only disable if you have a reason
   ```yaml
   # GOOD
   - name: Bootstrap FluxVale server
     hosts: k3s_nodes
     become: true
     gather_facts: true
     roles:
       - ssh
       - k3s
   ```

2. **Role Ordering**
   - Order roles by dependency (prerequisites first)
   - Document role purpose in comments
   - Group related roles with section comments
   ```yaml
     roles:
       # Task 2.1: Base system hardening
       - ssh
       - ufw
       - fail2ban

       # Task 2.2: k3s installation
       - k3s
   ```

3. **Variables**
   - Pass role variables via `vars:` at play level or in `group_vars/`
   - Don't hardcode values in playbooks — use inventory or defaults
   - Use `ansible-playbook -i inventory.yml --limit` for targeting

### Roles

1. **Role Structure**
   - Follow standard role layout:
     ```
     roles/<name>/
     ├── tasks/main.yml
     ├── handlers/main.yml
     ├── defaults/main.yml
     ├── templates/
     └── files/
     ```
   - Keep `tasks/main.yml` focused — split into `tasks/<subtask>.yml` if >50 lines
   - Use `include_tasks` for modular subtasks

2. **Tasks**
   - Every task should have a descriptive `name`
   - Use fully qualified module names (`ansible.builtin.copy`, not just `copy`)
   - Order tasks logically (install → configure → start → verify)
   - Use `notify` for handlers, don't call handlers directly
   ```yaml
   # GOOD
   - name: Ensure socat is installed
     ansible.builtin.package:
       name: socat
       state: present

   - name: Create systemd service for port forwarding
     ansible.builtin.template:
       src: traefik-port-forward.service.j2
       dest: "/etc/systemd/system/traefik-port-forward-{{ item.host_port }}.service"
       mode: "0644"
     loop: "{{ traefik_routing_port_forwards }}"
     notify: "Reload systemd daemon"
   ```

3. **Idempotency**
   - All tasks should be idempotent (safe to run multiple times)
   - Use `state: present` not `state: installed` for packages
   - Use `changed_when` for shell/command tasks that are idempotent
   - Use `changed_when: false` for verification/read-only tasks
   ```yaml
   # GOOD — idempotent with changed_when
   - name: Upgrade Traefik via Helm
     ansible.builtin.command: >
       helm upgrade --install traefik traefik/traefik
       --namespace platform
     register: helm_upgrade
     changed_when: true

   # GOOD — read-only verification
   - name: Verify Traefik Service ports
     ansible.builtin.command: >
       kubectl get svc -n platform -l app.kubernetes.io/name=traefik
     changed_when: false
   ```

4. **Handlers**
   - Handlers should have descriptive names
   - Use `listen` for multiple tasks notifying the same handler
   - Keep handlers simple — they run at the end of the play
   ```yaml
   # handlers/main.yml
   - name: Reload systemd daemon
     ansible.builtin.systemd:
       daemon_reload: true
   ```

5. **Templates**
   - Use Jinja2 templates (`.j2` extension) for dynamic files
   - Provide sensible defaults for all template variables
   - Validate template output with `ansible-playbook --check`
   - Use `template` module, not `copy` with inline content

6. **Variables & Defaults**
   - Define defaults in `defaults/main.yml` (lowest precedence)
   - Use `vars/` for role-specific vars (higher precedence)
   - Document complex variables with comments
   - Use `__` prefix for private/internal variables
   ```yaml
   # defaults/main.yml
   traefik_routing_namespace: platform
   traefik_routing_chart_version: "35.2.0"
   traefik_routing_port_forwards: []
   ```

### Security

1. **Secrets**
   - Never hardcode passwords or API keys in playbooks
   - Use Ansible Vault for encrypted secrets
   - Use `ansible-vault encrypt` for sensitive files
   - Reference vault files in `ansible.cfg` or via `--vault-password-file`
   ```yaml
   # BAD
   - name: Set database password
     ansible.builtin.lineinfile:
       line: "password: secret123"

   # GOOD
   - name: Set database password
     ansible.builtin.lineinfile:
       line: "password: {{ db_password }}"
     # db_password is in group_vars/all/vault.yml (ansible-vault encrypted)
   ```

2. **File Permissions**
   - Always set `mode` on files and directories
   - Use string format for mode (octal without leading zero): `mode: "0644"`
   - Sensitive files should be `mode: "0600"` or `mode: "0400"`
   - Don't leave default permissions (often too permissive)
   ```yaml
   - name: Copy kubeconfig
     ansible.builtin.copy:
       src: "{{ kubeconfig_local_path }}"
       dest: "/etc/kubernetes/admin.conf"
       mode: "0600"
   ```

3. **SSH & Access**
   - Disable password auth in SSH role
   - Use key-based authentication only
   - Disable root login after bootstrap
   - Document which ports are opened in UFW/firewall role

4. **Command Execution**
   - Avoid `shell` module when `command` suffices (shell is less secure)
   - Never use `shell` with user input without sanitization
   - Use `no_log: true` for tasks that handle secrets
   ```yaml
   - name: Create secret
     ansible.builtin.command: >
       kubectl create secret generic my-secret
       --from-literal=password={{ secret_value }}
     no_log: true
   ```

### Idioms & Best Practices

1. **Loops**
   - Use `loop` for iterating over lists
   - Use `with_items` only for legacy compatibility
   - Use `loop_control` for custom loop variables
   ```yaml
   - name: Create namespaces
     ansible.builtin.command: >
       kubectl create namespace {{ item }}
     loop:
       - fluxvale-staging
       - fluxvale-production
       - platform
   ```

2. **Conditionals**
   - Use `when` for conditional tasks
   - Keep conditions readable — extract complex logic to vars
   - Use `ansible_facts` for OS-specific conditions
   ```yaml
   - name: Install Debian-specific packages
     ansible.builtin.apt:
       name: systemd-timesyncd
       state: present
     when: ansible_os_family == "Debian"
   ```

3. **Error Handling**
   - Use `ignore_errors: true` sparingly — document why
   - Use `failed_when` for custom failure conditions
   - Use `rescue` blocks in blocks for error recovery
   ```yaml
   - name: Ensure resource exists
     block:
       - name: Try to create resource
         ansible.builtin.command: kubectl create -f /tmp/resource.yaml
     rescue:
       - name: Resource may already exist
         ansible.builtin.debug:
           msg: "Resource creation failed, may already exist"
   ```

4. **Tags**
   - Use tags for selective execution
   - Tag roles and tasks consistently
   - Common tags: `bootstrap`, `install`, `configure`, `verify`
   ```yaml
   - name: Install k3s
     ansible.builtin.command: /tmp/k3s-install.sh
     tags: [install, k3s]
   ```

### Inventory

1. **Structure**
   - Use `inventory.yml` (YAML format) not `inventory.ini`
   - Group hosts logically (`k3s_nodes`, `control_plane`, `workers`)
   - Use `children` for nested groups
   - Document group purposes in comments
   ```yaml
     k3s_nodes:
       children:
         control_plane:
           hosts:
             nuremberg:
               ansible_host: 159.195.151.119
               region: nuremberg
         workers:
           hosts:
             worker1:
               ansible_host: 192.168.1.10
   ```

2. **Variables**
   - Set host-specific vars under the host entry
   - Set group-specific vars in `group_vars/<group>.yml`
   - Keep inventory clean — move complex vars to `group_vars/`
   - Use `ansible_user` to specify the SSH user

3. **Security**
   - Never commit real IP addresses to public repos (use `.example` files)
   - Provide `inventory.example.yml` as a template
   - Document how to create `inventory.yml` from the example

### Testing & Validation

1. **Check Mode**
   - Test playbooks with `--check` before running on production
   - Ensure tasks support check mode (add `check_mode: false` if they don't)
   - Use `--diff` to preview changes
   ```bash
   ansible-playbook -i inventory.yml bootstrap.yml --check --diff
   ```

2. **Syntax Check**
   - Always run `ansible-playbook --syntax-check` before committing
   - Use `yamllint` for YAML validation
   - Use `ansible-lint` for Ansible best practices
   ```bash
   ansible-playbook -i inventory.yml bootstrap.yml --syntax-check
   ansible-lint infra/ansible/
   ```

3. **Linting**
   - `ansible-lint` enforces naming conventions, idempotency, and security
   - Fix all `ansible-lint` warnings before committing
   - Configure `.ansible-lint` for project-specific rules

4. **Dry Run**
   - Use `ansible-playbook --check --diff` for dry runs
   - Verify handlers are triggered correctly
   - Check that `changed_when` logic works as expected

### Kubernetes Integration

1. **kubectl via Ansible**
   - Set `KUBECONFIG` environment variable on kubectl tasks
   - Use `changed_when` to make kubectl idempotent
   - Verify resources after creation with `changed_when: false`
   ```yaml
   - name: Apply manifest
     ansible.builtin.command: kubectl apply -f /tmp/manifest.yaml
     environment:
       KUBECONFIG: "{{ kubeconfig_path }}"
     register: apply_result
     changed_when: "'unchanged' not in apply_result.stdout"
   ```

2. **Helm via Ansible**
   - Use `helm upgrade --install` for idempotency
   - Pin chart versions for reproducibility
   - Wait for deployments with `kubectl wait`
   ```yaml
   - name: Upgrade Traefik via Helm
     ansible.builtin.command: >
       helm upgrade --install traefik traefik/traefik
       --namespace platform
       --version 35.2.0
     environment:
       KUBECONFIG: "{{ kubeconfig_path }}"
   ```

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: infra/ansible/roles/traefik/tasks/main.yml
LINE: 15
ISSUE: Missing mode on file copy (security risk)
SEVERITY: critical
FIX:
  # Before
  - name: Copy values file
    ansible.builtin.copy:
      src: "{{ values_file }}"
      dest: "/tmp/values.yaml"

  # After
  - name: Copy values file
    ansible.builtin.copy:
      src: "{{ values_file }}"
      dest: "/tmp/values.yaml"
      mode: "0644"
```

Severity levels:
- **critical**: Security vulnerability (exposed secrets, missing auth, overly permissive files)
- **high**: Non-idempotent task, missing error handling, breaking change
- **medium**: Missing documentation, suboptimal role structure, missing tags
- **low**: Style inconsistency, naming issue, missing handler

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when `infra/ansible/**` files change:

```
Task: Review the following Ansible diff using the review-ansible skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Ansible playbook
```
