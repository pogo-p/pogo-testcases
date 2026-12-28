// want: hangs

package main

import (
	"errors"
	"fmt"
	"os"
	"os/signal"
	"syscall"
)

var errStop, errOther = errors.New("stop"), errors.New("other")

func work() error { return fmt.Errorf("%w: %v", errStop, errOther) }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	<-sig
	if errors.Is(work(), errStop) {
		select {}
	}
}
