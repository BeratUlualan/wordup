# Runs a command and stops it, with everything it started, after some seconds or when WordUp is cancelled.
#   perl limit.pl <seconds> <command> <arguments>...
# Ends with the command's own exit code, or 142 when the time is up.
use strict;
use POSIX qw(setsid WNOHANG);

my $seconds = shift;
my $child = fork();
defined $child or die "fork: $!";
if (!$child) {
    setsid();    # a group of its own, so that all of it can be stopped at once
    exec { $ARGV[0] } @ARGV or do { print STDERR "$ARGV[0]: $!\n"; POSIX::_exit(127) };
}

sub stop {
    my $code = shift;
    $SIG{ALRM} = 'IGNORE';
    kill 'TERM', -$child;
    for (1 .. 20) {                       # up to a second to end by itself
        waitpid($child, WNOHANG);
        last unless kill 0, -$child;
        select undef, undef, undef, 0.05;
    }
    kill 'KILL', -$child;
    exit $code;
}
$SIG{ALRM} = sub { stop(142) };
$SIG{$_} = sub { stop(143) } for qw(TERM INT HUP);
alarm $seconds;

1 while waitpid($child, 0) == -1 && $!{EINTR};
my $status = $?;
stop(128 + ($status & 127)) if $status & 127;    # it was killed, so don't leave its children behind
exit $status >> 8;
