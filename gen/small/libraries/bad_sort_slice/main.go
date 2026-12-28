// want: hangs

package main

import (
	"os"
	"os/signal"
	"sort"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	type job struct {
		at   int
		done chan bool
	}
	ready := make(chan bool)
	close(ready)
	jobs := []job{{2, ready}, {1, make(chan bool)}}
	sort.Slice(jobs, func(i, j int) bool { return jobs[i].at < jobs[j].at })
	<-sig
	<-jobs[0].done
}
