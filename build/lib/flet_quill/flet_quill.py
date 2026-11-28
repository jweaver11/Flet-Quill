import json
from dataclasses import field
import flet as ft
from typing import Optional, Any

@ft.control("FletQuill")
class FletQuill(ft.LayoutControl):
    """
    Combined Quill toolbar + editor in a single control.
    """

    show_toolbar_divider: bool = True
    show_line_height_button: bool = False
    center_toolbar: bool = False
    placeholder_text: Optional[str] = "Enter text here..."
    enable_selection_toolbar: bool = False
    tooltip: Optional[str] = None
    toolbar_buttons: list[ft.Control] = field(default_factory=list)
    font_sizes: Optional[list[int]] = None

    # Content passed as Delta ops list.
    text_data: Optional[list[dict[str, Any]]] = None

    async def save(self) -> list[dict[str, Any]]:
        """
        Returns the current editor content as a Delta ops list.

        Example::

            data = await quill.save()
        """
        result = await self._invoke_method("get_delta")
        return json.loads(result)


@ft.control("FletQuillEditor")
class FletQuillEditor(ft.LayoutControl):
    """
    Standalone Quill editor.  Pair with FletQuillToolbar via a shared
    controller_id to support multiple editors driven by a single toolbar.
    """

    controller_id: str = "default"
    placeholder_text: Optional[str] = "Enter text here..."
    enable_selection_toolbar: bool = False
    # Initial content as Delta ops list.
    text_data: Optional[list[dict[str, Any]]] = None

    async def save(self) -> list[dict[str, Any]]:
        """
        Returns the current editor content as a Delta ops list.

        Example::

            data = await editor.save()
        """
        result = await self._invoke_method("get_delta")
        return json.loads(result)


@ft.control("FletQuillToolbar")
class FletQuillToolbar(ft.Control):
    """
    Standalone Quill toolbar.  Set controller_id to match the active
    FletQuillEditor to control it.  Changing controller_id at runtime
    seamlessly transfers toolbar control to the new editor.
    """

    controller_id: str = "default"
    show_toolbar_divider: bool = True
    show_line_height_button: bool = True
    center_toolbar: bool = False
    font_sizes: Optional[list[int]] = None
    toolbar_buttons: list[ft.Control] = field(default_factory=list)
