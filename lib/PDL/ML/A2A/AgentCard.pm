package PDL::ML::A2A::AgentCard;

use 5.016;
use strict;
use warnings;
use Carp qw(croak);
use JSON::PP qw(encode_json decode_json);

our $VERSION = '0.002';

sub new {
    my ($class, %args) = @_;
    croak 'name is required' unless defined $args{name} && length $args{name};
    croak 'url is required'  unless defined $args{url}  && length $args{url};
    return bless {
        name         => $args{name},
        description  => $args{description}  // '',
        url          => $args{url},
        version      => $args{version}      // '0.001',
        capabilities => $args{capabilities} // { streaming => JSON::PP::false, pushNotifications => JSON::PP::false },
        skills       => $args{skills}       // [],
    }, $class;
}

sub to_hash {
    my ($self) = @_;
    return { %$self };
}

sub to_json {
    my ($self) = @_;
    return encode_json($self->to_hash);
}

sub from_json {
    my ($class, $json) = @_;
    my $data = decode_json($json);
    return $class->new(%$data);
}

1;

__END__

=head1 NAME

PDL::ML::A2A::AgentCard - Description of an agent, for the Agent-to-Agent protocol

=head1 DESCRIPTION

An agent card tells other agents an agent's name, address, and abilities.
L<PDL::ML::A2A::Client/fetch_agent_card> downloads one from a server.

=head1 METHODS

=head2 new

=for ref

Make an agent card.

=for usage

    my $card = PDL::ML::A2A::AgentCard->new(
        name        => 'adder',
        url         => 'http://localhost:8080/',
        description => 'Adds numbers',
        version     => '1.0',
        skills      => [ { id => 'add', name => 'Add' } ],
    );

C<name> and C<url> are required. C<capabilities> is a hashref, which by default
says that the agent supports neither streaming nor push notifications.

=head2 to_hash

=for ref

Return the card as a plain hashref.

=for usage

    my $hash = $card->to_hash;

The copy is shallow.

=head2 to_json

=for ref

Return the card as JSON text.

=for usage

    my $json = $card->to_json;

=head2 from_json

=for ref

Make an agent card from JSON text.

=for usage

    my $card = PDL::ML::A2A::AgentCard->from_json($json);

=head1 COPYRIGHT AND LICENSE

Copyright (c) 2026 by Google LLC. Same terms as Perl itself.

=cut
