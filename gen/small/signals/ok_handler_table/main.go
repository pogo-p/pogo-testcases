// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ch := make(chan os.Signal, 1)
	done := make(chan int)
	h := map[os.Signal]func(){syscall.SIGTERM: func() { close(done) }}
	for s := range h {
		signal.Notify(ch, s)
	}
	go func() {
		for s := range ch {
			h[s]()
		}
	}()
	<-done
}
