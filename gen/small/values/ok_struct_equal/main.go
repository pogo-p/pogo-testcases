// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type code struct{ n int }

func (code) Error() string { return "" }

func work(n int) error { return code{n} }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	<-sig
	if a, b := (code{3}), (code{4}); a == b || work(3) != work(3) || work(3) == work(4) {
		select {}
	}
}
