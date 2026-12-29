# Security

| Topic | What I do |
|---|---|
| Identity | IAM user `eks-admin` for CLI work. The root login is only for the console, with its own view-only access entry |
| Keys | Only in `~/.aws/credentials`, entered with `aws configure`. Never in a file, a screenshot or a chat |
| Exposed key | One key was shown once. I rotated it and deleted the old one |
| Git | `.gitignore` blocks `*.pem`, `*.key`, `.env` and `.aws/` |
| Key pair | The `.pem` file stays on my machine |
| Argo CD | I changed the first admin password and deleted `argocd-initial-admin-secret`. The password is never written in the repo |
| Screenshots | Account number, ARNs, public IPs, load balancer address and email are hidden before commit |
| Console access | Separate EKS access entry with `AmazonEKSAdminViewPolicy` (read-only) |

## Still to improve

- Put worker nodes in the private subnets.
- Use IAM roles for service accounts (Pod Identity) for add-ons.
- Add network policies for the `dev` namespace.
- Restrict the API server endpoint to known addresses.
