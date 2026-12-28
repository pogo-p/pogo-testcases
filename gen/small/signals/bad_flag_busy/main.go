// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	c := make(chan os.Signal, 1)
	signal.Notify(c, syscall.SIGTERM)
	n := 0
	for {
		n++
		if n == -1 {
			<-c
			return
		}
	}
}
