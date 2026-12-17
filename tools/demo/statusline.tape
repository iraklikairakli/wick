Output "/out/_scratch-statusline.gif"
Source "/home/alex/wick/tools/demo/common.tape"
Set Theme {}
Set Height 300
Set Width 1900
Set FontSize 15
Hide
Type "cd ~/projects/api && clear && WICK_GREETING=0 exec zsh" Enter
Sleep 2s
Show
Type "clear; wick preview; sleep 9" Enter
Sleep 2s
Screenshot "/out/statusline.png"
