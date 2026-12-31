// Included inside the transmitter and receiver modules.
// 32 symbols = four repeats of an eight-nibble stress pattern.
// Each adjacent complement toggles all four lanes; the other transitions
// exercise a different set of lanes.
function [3:0] pattern_symbol;
    input [4:0] index;
    begin
        case (index[2:0])
            3'd0: pattern_symbol = 4'h1;
            3'd1: pattern_symbol = 4'hE;
            3'd2: pattern_symbol = 4'h2;
            3'd3: pattern_symbol = 4'hD;
            3'd4: pattern_symbol = 4'h4;
            3'd5: pattern_symbol = 4'hB;
            3'd6: pattern_symbol = 4'h8;
            default: pattern_symbol = 4'h7;
        endcase
    end
endfunction
