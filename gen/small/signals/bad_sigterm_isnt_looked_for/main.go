// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ch := make(chan os.Signal, 1)
	signal.Notify(ch, syscall.SIGHUP, syscall.SIGTERM)
	for s := range ch {
		if s == syscall.SIGINT {
			return
		}
	}
}
