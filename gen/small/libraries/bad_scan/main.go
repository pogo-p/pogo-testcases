// want: hangs

package main

import (
	"fmt"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	var n int
	r, w, _ := os.Pipe()
	w.WriteString("3\n")
	fmt.Fscan(r, &n)
	<-sig
	if n == 3 {
		select {}
	}
}
