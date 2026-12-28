// want: hangs, rarely

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ch := make(chan os.Signal, 1)
	signal.Notify(ch)
	for s := range ch {
		if s == syscall.SIGTERM {
			return
		}
	}
}
