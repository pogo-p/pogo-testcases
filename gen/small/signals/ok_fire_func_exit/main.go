// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	on := func(s os.Signal, f func()) {
		ch := make(chan os.Signal, 1)
		signal.Notify(ch, s)
		go func() { <-ch; f() }()
	}
	on(syscall.SIGTERM, func() { os.Exit(0) })
	select {}
}
