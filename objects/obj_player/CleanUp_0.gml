/// @description Release optional model resources
if (!is_undefined(asylum_juni_lab))
{
    juni_free(asylum_juni_lab.juni);
    asylum_juni_lab = undefined;
}
