Output "/out/demo.gif"
Source "/home/alex/wick/tools/demo/common.tape"
Set Theme {}

Hide
Type "cd ~/projects/api && clear && exec zsh" Enter
Sleep 2s
Show
Sleep 1.5s

Type "git log --oneline" Sleep 300ms Enter
Sleep 1.5s

# the ☸ context shows up only while you type a Kubernetes command
Type "kubectl get pods" Sleep 1.2s Enter
Sleep 2s

Type "kubectx shop-prod" Sleep 500ms Enter
Sleep 1s
Type "kubectl delete pod worker-6c9b7f4d2-9jx7l" Sleep 700ms Enter
Sleep 1.5s
Type "n" Enter
Sleep 1.5s

Type "clear" Enter
# describe it in words → the command lands on your prompt, you check it, Enter runs it
Type "ai show the 5 biggest files here" Sleep 400ms Enter
Sleep 3s
Enter
Sleep 2.5s

# Alt+R: what did I run in this directory?
Alt+r
Sleep 1.5s
Type "pods"
Sleep 1.2s
Enter
Sleep 1.5s
