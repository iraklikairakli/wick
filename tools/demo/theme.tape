Output "/out/_scratch-@THEME@.gif"
Source "/home/alex/wick/tools/demo/common.tape"
Set Theme {}
Set Height 640
Hide
Type "wick theme @THEME@ >/dev/null; cd ~/projects/api && clear && exec zsh" Enter
Sleep 2.5s
Show
Type "git log --oneline" Enter
Sleep 600ms
Type "kubectl get pods" Enter
Sleep 600ms
Type "kubectl get pods"
Sleep 1s
Screenshot "/out/theme-@THEME@.png"
