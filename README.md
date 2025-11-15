# Implantação Completa de Aplicação Web com Kubernetes

**Resumo**
Este repositório contém uma implantação completa de aplicação web com  kubernetes.

---

## Estrutura dos arquivos

```
k8s/
├─ README.md                       <- /
├─ namespace.yaml                  <- Namespace web-server
├─ configmap-index.yaml            <- ConfigMap com página HTML
├─ secret-app.yaml                 <- Secret com APP_PASSWORD
├─ deployment-nginx.yaml           <- Deployment (nginx, mount ConfigMap, env Secret, probes)
├─ service-clusterip.yaml          <- Service ClusterIP
├─ deploy.sh                       <- Script para aplicar todos os manifests
├─ service-nodeport.yaml           <- Service NodePort
└─ cleanup.sh                      <- Script para limpar (deletar namespace)
```

---

## Pré-requisitos

- `kubectl` instalado e configurado apontando para um cluster (minikube, kind, k3s, AKS, EKS, GKE, etc.).
- Permissões para criar Namespaces, Deployments e Services no cluster.

---

## Como usar

1. Clone ou copie os arquivos para uma pasta local.
2. Dê permissão de execução aos scripts:

```bash
chmod +x deploy.sh cleanup.sh
```

3. Execute o deploy:

```bash
./deploy.sh
```

O script criará o namespace `web-server` e aplicará os manifests na ordem correta.

4. Verificações úteis:

```bash
kubectl get ns
kubectl get all -n web-server
kubectl describe deploy web-nginx -n web-server
kubectl logs -n web-server -l app=web
# Comando para mostrar as variáveis de ambiente de um Pod
kubectl exec -n web-server -it $(kubectl get pod -n web-nginx -l app=web -o jsonpath='{.items[0].metadata.name}') -- printenv | grep APP_PASSWORD
```

5. Acesse localmente via port-forward (exemplo):

```bash
kubectl port-forward -n web-server deploy/web-nginx 8080:80
# abrir http://localhost:8080
```

6. Para remover tudo (limpeza):

```bash
./cleanup.sh
# ou
kubectl delete namespace web-server
```

---

## Conteúdo dos arquivos (manifests)

### namespace.yaml

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: web-server
```


### configmap-index.yaml

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: pagina-index
  namespace: web-server
data:
  index.html: |
    <html>
      <body>
        <h1>Olá, Kubernetes — Aula</h1>
        <p>Versão: v1</p>
      </body>
    </html>
```


### secret-app.yaml

> Observação: este arquivo usa `stringData` para conveniência (não codifica em base64). Em ambientes reais, prefira `kubectl create secret` para não manter senhas em arquivos.

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: segredos-app
  namespace: web-server
type: Opaque                  # Tipo de Secret padrão no Kubernetes;
stringData:                   # Campo que permite escrever valores em texto puro;
  APP_PASSWORD: "minha-senha"
```


### deployment-nginx.yaml

```yaml
apiVersion: apps/v1              # Versão da API usada para criar Deployments
kind: Deployment                 # Tipo do recurso: um Deployment gerencia réplicas de Pods

metadata:
  name: web-nginx                # Nome do Deployment
  namespace: web-server          # Namespace onde será criado

spec:
  replicas: 2                    # Quantidade de Pods que o Deployment vai manter ativos
  selector:
    matchLabels:
      app: web                   # O Deployment controla apenas Pods que tenham esse label

  template:                      # Modelo do Pod que será criado pelo Deployment
    metadata:
      labels:
        app: web                 # Label aplicado aos Pods (deve combinar com o selector acima)

    spec:
      containers:
      - name: nginx              # Nome do container dentro do Pod
        image: nginx:1.23        # Imagem Docker usada (versão 1.23 do NGINX)

        ports:
        - containerPort: 80      # Porta exposta dentro do container (NGINX usa a porta 80)

        volumeMounts:
        - name: pagina           # Nome do volume que será montado
          mountPath: /usr/share/nginx/html/index.html  # Onde o arquivo será colocado dentro do NGINX
          subPath: index.html    # Permite montar APENAS o arquivo index.html dentro do diretório do NGINX

        env:
        - name: APP_PASSWORD     # Variável de ambiente dentro do container
          valueFrom:
            secretKeyRef:        # Diz que a variável vem de um Secret
              name: segredos-app # Nome do Secret
              key: APP_PASSWORD  # Chave dentro do Secret cujo valor será carregado

        readinessProbe:          # Verifica quando o container está pronto para receber tráfego
          httpGet:
            path: /              # Faz GET na raiz do servidor
            port: 80             # Porta interna do container
          initialDelaySeconds: 5 # Aguarda 5s antes de iniciar os testes
          periodSeconds: 5       # Executa o teste a cada 5s

        livenessProbe:           # Verifica se o container está saudável
          httpGet:
            path: /              # Teste básico via HTTP
            port: 80
          initialDelaySeconds: 10 # Aguarda 10s após o início antes de testar
          periodSeconds: 10       # Testa a cada 10s

      volumes:
      - name: pagina             # Declaração do volume chamado 'pagina'
        configMap:
          name: pagina-index     # Esse volume vem do ConfigMap contendo o arquivo index.html

```


### service-clusterip.yaml

Um ClusterIP é o tipo de Service padrão do Kubernetes. Ele cria um endereço IP virtual interno dentro do cluster.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: svc-web
  namespace: web-server
spec:
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80        # porta dentro do contêiner para onde o Service deve enviar o tráfego.
    protocol: TCP
  type: ClusterIP
```


### service-nodeport.yaml
Um NodePort é um tipo de Service que expõe um Pod para fora do cluster, abrindo uma porta fixa em todos os nós do cluster.
```yaml
apiVersion: v1
kind: Service
metadata:
  name: svc-web-nodeport
  namespace: web-server
spec:
  type: NodePort            # Tipo de Service que expõe o serviço externamente
  selector:
    app: web
  ports:
    - port: 80             # Porta do Service dentro do cluster
      targetPort: 80       # Porta do Pod (container) que recebe o tráfego
      nodePort: 30080      # Porta aberta em cada Node para tráfego externo
```
http://IP-do-node:30080 → NodePort Service → Pod (targetPort 80)

---

## Automatização por Scripts

### deploy.sh

```bash
#!/usr/bin/env bash
set -euo pipefail

NAMESPACE=web-server

echo "Criando namespace $NAMESPACE (se não existir)..."
kubectl apply -f namespace.yaml

echo "Aplicando ConfigMap..."
kubectl apply -f configmap-index.yaml

echo "Aplicando Secret..."
kubectl apply -f secret-app.yaml

echo "Aplicando Deployment..."
kubectl apply -f deployment-nginx.yaml

echo "Aplicando Service ClusterIP..."
kubectl apply -f service-clusterip.yaml

# Service NodePort é opcional — descomente se quiser aplicar
# kubectl apply -f service-nodeport.yaml

echo "Aguardando rollout do deployment..."
kubectl rollout status deployment/web-nginx -n $NAMESPACE

echo "Recursos aplicados com sucesso no namespace $NAMESPACE."
kubectl get all -n $NAMESPACE
```

### cleanup.sh

```bash
#!/usr/bin/env bash
set -euo pipefail

NAMESPACE=web-server

echo "Deletando namespace $NAMESPACE (isso removerá todos os recursos dentro dele)..."
kubectl delete namespace $NAMESPACE --ignore-not-found

echo "Limpeza solicitada executada."
```

---

## Comandos úteis

- Listar namespace:
  - `kubectl get ns`
- Ver pods/serviços/deploys no namespace:
  - `kubectl get all -n web-server`
- Ver eventos e descrições:
  - `kubectl describe pod <pod> -n web-server`
- Logs:
  - `kubectl logs -n web-server <pod>`
- Acessar shell do pod:
  - `kubectl exec -n web-server -it <pod> -- /bin/sh`
- Port-forward para teste local:
  - `kubectl port-forward -n web-server deploy/web-nginx 8080:80`

---

## Troubleshooting

- *Pods permanecem em CrashLoopBackOff*: ver `kubectl logs` e `kubectl describe` para eventos; verificar probes e volumes.
- *ConfigMap não aparece montado*: confirmar `namespace` e o nome do ConfigMap.
- *Variável de ambiente não definida*: confirmar `secretKeyRef` e se o Secret está no mesmo namespace.
- *Service inacessível*: se for ClusterIP, só é acessível dentro do cluster ou via `port-forward` / Ingress / NodePort.

---

